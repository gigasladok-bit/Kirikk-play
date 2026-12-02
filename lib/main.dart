import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:audio_session/audio_session.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

const Color kBg = Color(0xFF101010);
const Color kCard = Color(0xFF1C1C1E);
const Color kNavBg = Color(0xFF222224);
const Color kAccent = Color(0xFFFFCC00);
const Color kAccentOrange = Color(0xFFFF7A00);

const String kSupabaseUrl = 'https://supabase.co';
const String kSupabaseKey = 'sb_publishable_Yf-AIZ7tSuMLQkDPBdIpHw_kZf71mph';

final YoutubeExplode yt = YoutubeExplode();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Supabase.initialize(url: kSupabaseUrl, anonKey: kSupabaseKey)
        .timeout(const Duration(seconds: 3));
  } catch (e) {
    debugPrint('SUPA INIT: $e');
  }
  await PrefsService.load();
  await AudioService.instance.init();
  runApp(const KirikkPlayApp());
}

class Track {
  final String id;
  final String title;
  final String author;
  final String? localPath;
  String? streamUrl;

  Track({
    required this.id,
    required this.title,
    required this.author,
    this.localPath,
    this.streamUrl,
  });

  String get thumbnail => 'https://youtube.com';

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'author': author,
        'localPath': localPath,
      };

  factory Track.fromJson(Map<String, dynamic> j) => Track(
        id: j['id'] as String,
        title: j['title'] as String,
        author: j['author'] as String,
        localPath: j['localPath'] as String?,
      );
}

class PrefsService {
  static List<String> searchHistory = [];
  static List<String> likedTracksJson = [];

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    searchHistory = p.getStringList('searchHistory') ?? [];
    likedTracksJson = p.getStringList('likedTracks') ?? [];
  }

  static Future<void> addHistory(String q) async {
    if (q.isEmpty) return;
    searchHistory.remove(q);
    searchHistory.insert(0, q);
    if (searchHistory.length > 10) searchHistory.removeLast();
    final p = await SharedPreferences.getInstance();
    await p.setStringList('searchHistory', searchHistory);
  }

  static Future<void> toggleLike(Track t) async {
    final p = await SharedPreferences.getInstance();
    final jsonStr = jsonEncode(t.toJson());
    if (likedTracksJson.contains(jsonStr)) {
      likedTracksJson.remove(jsonStr);
    } else {
      likedTracksJson.add(jsonStr);
    }
    await p.setStringList('likedTracks', likedTracksJson);
  }

  static bool isLiked(Track t) => likedTracksJson.contains(jsonEncode(t.toJson()));
}

class CacheService {
  static Future<List<Track>> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('cached_tracks');
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list.map((e) => Track.fromJson(e)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> save(List<Track> tracks) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('cached_tracks', jsonEncode(tracks.map((e) => e.toJson()).toList()));
  }

  static Future<Track> download(Track t, String url, Function(double) onProgress) async {
    final dir = await getApplicationDocumentsDirectory();
    final f = File('${dir.path}/music_${t.id}.m4a');
    final client = http.Client();
    try {
      final req = http.Request('GET', Uri.parse(url));
      req.headers['User-Agent'] =
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';
      final resp = await client.send(req);
      final total = resp.contentLength ?? 1;
      var recv = 0;
      final sink = f.openWrite();
      await for (final chunk in resp.stream) {
        sink.add(chunk);
        recv += chunk.length;
        onProgress(recv / total);
      }
      await sink.close();
      return Track(id: t.id, title: t.title, author: t.author, localPath: f.path);
    } finally {
      client.close();
    }
  }
}

class SupaService {
  static SupabaseClient get c => Supabase.instance.client;
  static User? get user {
    try {
      return c.auth.currentUser;
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveTrack(Track t) async {
    if (user == null) return;
    try {
      await c.from('user_tracks').upsert({
        'user_id': user!.id,
        'track_id': t.id,
        'title': t.title,
        'author': t.author,
      });
    } catch (_) {}
  }

  static Future<List<Track>> loadTracks() async {
    if (user == null) return [];
    final data = await c.from('user_tracks').select().eq('user_id', user!.id);
    return (data as List)
        .map((e) => Track(
              id: e['track_id'],
              title: e['title'],
              author: e['author'],
            ))
        .toList();
  }
}

class AudioService extends ChangeNotifier {
  static final AudioService instance = AudioService._();
  AudioService._();

  final AudioPlayer player = AudioPlayer();
  List<Track> queue = [];
  int currentIndex = -1;
  bool isShuffle = false;
  final Set<String> downloading = {};
  List<Track> cachedTracks = [];

  Track? get current =>
      (currentIndex >= 0 && currentIndex < queue.length) ? queue[currentIndex] : null;

  Future<void> init() async {
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
    } catch (_) {}
    cachedTracks = await CacheService.load();

    player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) next();
      notifyListeners();
    });
    player.positionStream.listen((_) => notifyListeners());
  }

  Future<void> playQueue(List<Track> tracks, int index) async {
    if (tracks.isEmpty) return;
    queue = List.from(tracks);
    currentIndex = index;
    await _playCurrent();
    notifyListeners();
  }

  Future<void> _playCurrent() async {
    final t = current;
    if (t == null) return;
    try {
      await player.stop();
      if (t.localPath != null && File(t.localPath!).existsSync()) {
        await player.setFilePath(t.localPath!);
      } else {
        if (t.streamUrl == null) {
          final manifest = await yt.videos.streamsClient.getManifest(t.id);
          t.streamUrl = manifest.audioOnly.withHighestBitrate().url.toString();
        }
        await player.setAudioSource(AudioSource.uri(
          Uri.parse(t.streamUrl!),
          headers: const {
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36'
          },
        ));
      }
      if (queue.length - currentIndex <= 2) _fetchRelated();
      player.play();
    } catch (e) {
      debugPrint('PLAY ERROR: $e');
    }
  }

  Future<void> toggle() async {
    if (player.playing) {
      await player.pause();
    } else {
      await player.play();
    }
    notifyListeners();
  }

  Future<void> next() async {
    if (queue.isEmpty) return;
    currentIndex = (isShuffle && queue.length > 1)
        ? Random().nextInt(queue.length)
        : (currentIndex + 1) % queue.length;
    await _playCurrent();
    notifyListeners();
  }

  Future<void> prev() async {
    if (queue.isEmpty) return;
    currentIndex = (currentIndex - 1 + queue.length) % queue.length;
    await _playCurrent();
    notifyListeners();
  }

  Future<void> _fetchRelated() async {
    if (current == null) return;
    try {
      final v = await yt.videos.get(current!.id);
      final rel = await yt.videos.getRelatedVideos(v);
      if (rel != null) {
        for (final r in rel.take(6)) {
          if (!queue.any((q) => q.id == r.id.value)) {
            queue.add(Track(
              id: r.id.value,
              title: r.title,
              author: r.author.replaceAll(' - Topic', '').trim(),
            ));
          }
        }
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> downloadTrack(Track t) async {
    if (downloading.contains(t.id) || cachedTracks.any((e) => e.id == t.id)) return;
    downloading.add(t.id);
    notifyListeners();
    try {
      final m = await yt.videos.streamsClient.getManifest(t.id);
      final url = m.audioOnly.withHighestBitrate().url.toString();
      final saved = await CacheService.download(t, url, (_) {});
      cachedTracks.insert(0, saved);
      await CacheService.save(cachedTracks);
      await SupaService.saveTrack(saved);
    } catch (_) {}
    downloading.remove(t.id);
    notifyListeners();
  }
}

class KirikkPlayApp extends StatelessWidget {
  const KirikkPlayApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kirikk Play',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: kBg,
        primaryColor: kAccent,
        colorScheme: const ColorScheme.dark(
          primary: kAccent,
          secondary: kAccentOrange,
          surface: kCard,
        ),
      ),
      home: const MainShell(),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tab = 0;

  @override
    void initState() {
    super.initState();
    AudioService.instance.addListener(_onUpdate);
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    AudioService.instance.removeListener(_onUpdate);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = AudioService.instance;
    final pages = [
      HomeScreen(onOpenCache: () => setState(() => _tab = 2)),
      const SearchScreen(),
      const CacheScreen(),
      const ProfileScreen(),
    ];
    return Scaffold(
      body: SafeArea(child: pages[_tab]),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (a.current != null)
            GestureDetector(
              onTap: () => showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: kBg,
                builder: (_) => const PlayerSheet(),
              ),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: kNavBg, borderRadius: BorderRadius.circular(18)),
                child: Row(
                  children: [
                    ClipOval(
                      child: CachedNetworkImage(
                        imageUrl: a.current!.thumbnail,
                        width: 42,
                        height: 42,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => const Icon(Icons.music_note, color: kAccent),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(a.current!.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          Text(a.current!.author,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: kAccent, fontSize: 11)),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        a.player.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        size: 30,
                      ),
                      onPressed: a.toggle,
                    ),
                    IconButton(
                      icon: const Icon(Icons.skip_next_rounded, size: 28),
                      onPressed: a.next,
                    ),
                  ],
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Icons.home_rounded,
                Icons.search_rounded,
                Icons.library_music_rounded,
                Icons.person_rounded
              ]
                  .asMap()
                  .entries
                  .map((e) => GestureDetector(
                        onTap: () => setState(() => _tab = e.key),
                        child: Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: _tab == e.key ? 22 : 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: _tab == e.key ? Colors.white : Colors.transparent,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Icon(
                            e.value,
                            color: _tab == e.key ? Colors.black : Colors.white70,
                          ),
                        ),
                      ))
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  final VoidCallback onOpenCache;
  const HomeScreen({super.key, required this.onOpenCache});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool loading = false;

  Future<void> _wave() async {
    setState(() => loading = true);
    try {
      final res = await yt.search.search('популярные треки Explicit OR Original');
      final list = res
          .take(12)
          .map((v) => Track(
                id: v.id.value,
                title: v.title,
                author: v.author.replaceAll(' - Topic', '').trim(),
              ))
          .toList();
      if (list.isNotEmpty) await AudioService.instance.playQueue(list, 0);
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final a = AudioService.instance;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 270,
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment.topCenter,
              radius: 1.2,
              colors: [
                kAccentOrange.withValues(alpha: 0.45),
                kAccent.withValues(alpha: 0.15),
                kBg,
              ],
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              GestureDetector(
                onTap: loading ? null : _wave,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: kAccent,
                      child: loading
                          ? const CircularProgressIndicator(color: Colors.black)
                          : const Icon(Icons.play_arrow_rounded, color: Colors.black, size: 34),
                    ),
                    const SizedBox(width: 12),
                    const Text('Моя волна',
                        style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const Text('Бесконечный поток без цензуры',
                  style: TextStyle(color: Colors.white70)),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text('Быстрый доступ',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _tile('Скачанное', '${a.cachedTracks.length} треков', Icons.download_rounded,
                widget.onOpenCache),
            _tile('Микс дня', 'Слушать', Icons.auto_awesome_rounded, _wave),
          ],
        ),
      ],
    );
  }

  Widget _tile(String t, String sub, IconData ic, VoidCallback tap) => GestureDetector(
        onTap: tap,
        child: Container(
          width: 150,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(colors: [kAccent, kAccentOrange]),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(ic, color: Colors.black, size: 32),
              const SizedBox(height: 12),
              Text(t, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
              Text(sub, style: const TextStyle(color: Colors.black87, fontSize: 12)),
            ],
          ),
        ),
      );
}
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final ctrl = TextEditingController();
  List<Track> res = [];
  bool load = false;

  Future<void> go([String? preset]) async {
    final q = (preset ?? ctrl.text).trim();
    if (q.isEmpty) return;
    if (preset != null) ctrl.text = preset;
    setState(() => load = true);
    await PrefsService.addHistory(q);
    try {
      final raw = await yt.search.search('$q Explicit OR Original');
      res = raw
          .take(15)
          .map((v) => Track(
                id: v.id.value,
                title: v.title,
                author: v.author.replaceAll(' - Topic', '').trim(),
              ))
          .toList();
    } catch (_) {}
    if (mounted) setState(() => load = false);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: ctrl,
            onSubmitted: (_) => go(),
            decoration: InputDecoration(
              filled: true,
              fillColor: kCard,
              hintText: 'Треки, артисты, альбомы',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                icon: const Icon(Icons.arrow_forward_rounded, color: kAccent),
                onPressed: () => go(),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        if (load) const LinearProgressIndicator(color: kAccent),
        Expanded(
          child: res.isNotEmpty
              ? ListView.builder(
                  itemCount: res.length,
                  itemBuilder: (_, i) => TrackTile(
                    t: res[i],
                    onTap: () => AudioService.instance.playQueue(res, i),
                  ),
                )
              : ListView(
                  children: PrefsService.searchHistory
                      .map((h) => ListTile(
                            leading: const Icon(Icons.history),
                            title: Text(h),
                            onTap: () => go(h),
                          ))
                      .toList(),
                ),
        ),
      ],
    );
  }
}

class TrackTile extends StatelessWidget {
  final Track t;
  final VoidCallback onTap;
  final bool del;
  const TrackTile({super.key, required this.t, required this.onTap, this.del = false});

  @override
  Widget build(BuildContext context) {
    final a = AudioService.instance;
    final ok = a.cachedTracks.any((e) => e.id == t.id);
    return ListTile(
      onTap: onTap,
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: CachedNetworkImage(
          imageUrl: t.thumbnail,
          width: 48,
          height: 48,
          fit: BoxFit.cover,
          errorWidget: (_, __, ___) => const Icon(Icons.music_note, color: kAccent),
        ),
      ),
      title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(t.author,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: kAccent, fontSize: 12)),
      trailing: del
          ? IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              onPressed: () async {
                if (t.localPath != null && File(t.localPath!).existsSync()) {
                  await File(t.localPath!).delete();
                }
                a.cachedTracks.removeWhere((e) => e.id == t.id);
                await CacheService.save(a.cachedTracks);
                a.notifyListeners();
              },
            )
          : a.downloading.contains(t.id)
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(color: kAccent, strokeWidth: 2),
                )
              : IconButton(
                  icon: Icon(
                    ok ? Icons.check_circle_rounded : Icons.download_rounded,
                    color: ok ? kAccent : Colors.white70,
                  ),
                  onPressed: () => a.downloadTrack(t),
                ),
    );
  }
}

class CacheScreen extends StatelessWidget {
  const CacheScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final list = AudioService.instance.cachedTracks;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text('Скачанное (${list.length})',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        ),
        Expanded(
          child: list.isEmpty
              ? const Center(
                  child: Text('В кэше пока пусто', style: TextStyle(color: Colors.white60)),
                )
              : ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (_, i) => TrackTile(
                    t: list[i],
                    del: true,
                    onTap: () => AudioService.instance.playQueue(list, i),
                  ),
                ),
        ),
      ],
    );
  }
}

class PlayerSheet extends StatelessWidget {
  const PlayerSheet({super.key});
  @override
  Widget build(BuildContext context) {
    final a = AudioService.instance;
    final t = a.current;
    if (t == null) return const SizedBox.shrink();
    final pos = a.player.position;
    final dur = a.player.duration ?? const Duration(seconds: 1);
    final maxMs = dur.inMilliseconds > 0 ? dur.inMilliseconds.toDouble() : 1.0;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            const Spacer(),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: CachedNetworkImage(
                imageUrl: t.thumbnail,
                width: 280,
                height: 280,
                fit: BoxFit.cover,
              ),
            ),
            const Spacer(),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                      Text(t.author, style: const TextStyle(color: kAccent)),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(
                    PrefsService.isLiked(t)
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: kAccent,
                    size: 28,
                  ),
                  onPressed: () async {
                    await PrefsService.toggleLike(t);
                    a.notifyListeners();
                  },
                ),
              ],
            ),
            Slider(
              value: pos.inMilliseconds.clamp(0, dur.inMilliseconds).toDouble(),
              max: maxMs,
              activeColor: kAccent,
              onChanged: (v) => a.player.seek(Duration(milliseconds: v.toInt())),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  icon: const Icon(Icons.skip_previous_rounded, size: 40),
                  onPressed: a.prev,
                ),
                CircleAvatar(
                  radius: 34,
                  backgroundColor: kAccent,
                  child: IconButton(
                    icon: Icon(
                      a.player.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      color: Colors.black,
                      size: 38,
                    ),
                    onPressed: a.toggle,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.skip_next_rounded, size: 40),
                  onPressed: a.next,
                ),
              ],
            ),
            const Spacer(),
          ],
        ),
      ),
    );
  }
}

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final emailC = TextEditingController(),
      passC = TextEditingController(),
      impC = TextEditingController();
  String status = '';

  @override
  Widget build(BuildContext context) {
    final u = SupaService.user;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(u?.email ?? 'Профиль (Supabase)',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          if (u == null) ...[
            TextField(
              controller: emailC,
              decoration: const InputDecoration(
                filled: true,
                fillColor: kCard,
                hintText: 'Email',
              ),
                          const SizedBox(height: 8),
            TextField(controller: passC, obscureText: true, decoration: const InputDecoration(filled: true, fillColor: kCard, hintText: 'Пароль')),
            const SizedBox(height: 8),
            Row(
              children: [
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: kAccent, foregroundColor: Colors.black),
                  onPressed: () async {
                    try {
                      await SupaService.c.auth.signInWithPassword(email: emailC.text.trim(), password: passC.text.trim());
                      setState(() {});
                    } catch (e) {
                      setState(() => status = '$e');
                    }
                  },
                  child: const Text('Войти'),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () async {
                    try {
                      await SupaService.c.auth.signUp(email: emailC.text.trim(), password: passC.text.trim());
                      setState(() {});
                    } catch (e) {
                      setState(() => status = '$e');
                    }
                  },
                  child: const Text('Регистрация'),
                ),
              ],
            ),
          ] else
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: kAccent, foregroundColor: Colors.black),
              onPressed: () async {
                setState(() => status = 'Загрузка из облака...');
                final list = await SupaService.loadTracks();
                for (final t in list) {
                  await AudioService.instance.downloadTrack(t);
                }
                setState(() => status = 'Готово!');
              },
              child: const Text('Восстановить кэш из облака'),
            ),
          const Divider(height: 28),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: kAccent, foregroundColor: Colors.black, minimumSize: const Size.fromHeight(46)),
            onPressed: () async {
              final res = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const VkImporter()));
              if (res != null && res.isNotEmpty) impC.text = res;
            },
            icon: const Icon(Icons.login_rounded),
            label: const Text('Забрать музыку из ВК'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              final f = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['txt', 'csv']);
              if (f != null && f.files.single.path != null) {
                impC.text = await File(f.files.single.path!).readAsString();
                setState(() {});
              }
            },
            icon: const Icon(Icons.folder_open),
            label: const Text('Загрузить .txt / .csv'),
          ),
          const SizedBox(height: 8),
          TextField(controller: impC, maxLines: 4, decoration: const InputDecoration(filled: true, fillColor: kCard, hintText: 'Исполнитель - Название...')),
          const SizedBox(height: 8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: kAccentOrange, foregroundColor: Colors.black, minimumSize: const Size.fromHeight(46)),
            onPressed: () async {
              final lines = impC.text.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
              for (int i = 0; i < lines.length; i++) {
                setState(() => status = 'Скачано $i из ${lines.length}');
                final found = await yt.search.search('${lines[i]} Explicit OR Original');
                if (found.isNotEmpty) {
                  final v = found.first;
                  await AudioService.instance.downloadTrack(Track(id: v.id.value, title: v.title, author: v.author.replaceAll(' - Topic', '').trim()));
                }
              }
              setState(() => status = 'Импорт завершён!');
            },
            child: const Text('Скачать всё в кэш'),
          ),
          if (status.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(status, style: const TextStyle(color: kAccent))),
        ],
      ),
    );
  }
}

class VkImporter extends StatefulWidget {
  const VkImporter({super.key});
  @override
  State<VkImporter> createState() => _VkImporterState();
}

class _VkImporterState extends State<VkImporter> {
  late final WebViewController wc;
  @override
  void initState() {
    super.initState();
    wc = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent('Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 Chrome/120.0.0.0 Mobile Safari/537.36')
      ..loadRequest(Uri.parse('https://vk.com'));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Войдите в ВК', style: TextStyle(fontSize: 15)),
        actions: [
          TextButton(
            onPressed: () async {
              final raw = await wc.runJavaScriptReturningResult("Array.from(document.querySelectorAll('.audio_row,.AudioRow')).map(r=>(r.querySelector('.audio_row__performers,.ai_artist')?.innerText||'')+' - '+(r.querySelector('.audio_row__title_inner,.ai_title')?.innerText||'')).filter(s=>s.length>5).join('\\n')");
              var t = raw.toString();
              if (t.startsWith('"')) t = t.substring(1, t.length - 1).replaceAll(r'\n', '\n');
              if (mounted) Navigator.pop(context, t);
            },
            child: const Text('Забрать', style: TextStyle(color: kAccent, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: WebViewWidget(controller: wc),
    );
  }
}
// END

class PlayerSheet extends StatelessWidget {
  const PlayerSheet({super.key});
  @override
  Widget build(BuildContext context) {
    final a = AudioService.instance;
    final t = a.current;
    if (t == null) return const SizedBox.shrink();
    final pos = a.player.position;
    final dur = a.player.duration ?? const Duration(seconds: 1);
    final maxMs = dur.inMilliseconds > 0 ? dur.inMilliseconds.toDouble() : 1.0;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            const Spacer(),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: CachedNetworkImage(imageUrl: t.thumbnail, width: 280, height: 280, fit: BoxFit.cover),
            ),
            const Spacer(),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                      Text(t.author, style: const TextStyle(color: kAccent)),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(PrefsService.isLiked(t) ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: kAccent, size: 28),
                  onPressed: () async {
                    await PrefsService.toggleLike(t);
                    a.notifyListeners();
                  },
                ),
              ],
            ),
            Slider(
              value: pos.inMilliseconds.clamp(0, dur.inMilliseconds).toDouble(),
              max: maxMs,
              activeColor: kAccent,
              onChanged: (v) => a.player.seek(Duration(milliseconds: v.toInt())),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(icon: const Icon(Icons.skip_previous_rounded, size: 40), onPressed: a.prev),
                CircleAvatar(
                  radius: 34,
                  backgroundColor: kAccent,
                  child: IconButton(icon: Icon(a.player.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.black, size: 38), onPressed: a.toggle),
                ),
                IconButton(icon: const Icon(Icons.skip_next_rounded, size: 40), onPressed: a.next),
              ],
            ),
            const Spacer(),
          ],
        ),
      ),
    );
  }
}

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final emailC = TextEditingController(), passC = TextEditingController(), impC = TextEditingController();
  String status = '';

  @override
  Widget build(BuildContext context) {
    final u = SupaService.user;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(u?.email ?? 'Профиль (Supabase)', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          if (u == null) ...[
            TextField(controller: emailC, decoration: const InputDecoration(filled: true, fillColor: kCard, hintText: 'Email')),
            const SizedBox(height: 8),
            TextField(controller: passC, obscureText: true, decoration: const InputDecoration(filled: true, fillColor: kCard, hintText: 'Пароль')),
            const SizedBox(height: 8),
            Row(
              children: [
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: kAccent, foregroundColor: Colors.black),
                  onPressed: () async {
                    try {
                      await SupaService.c.auth.signInWithPassword(email: emailC.text.trim(), password: passC.text.trim());
                      setState(() {});
                    } catch (e) {
                      setState(() => status = '$e');
                    }
                  },
                  child: const Text('Войти'),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () async {
                    try {
                      await SupaService.c.auth.signUp(email: emailC.text.trim(), password: passC.text.trim());
                      setState(() {});
                    } catch (e) {
                      setState(() => status = '$e');
                    }
                  },
                  child: const Text('Регистрация'),
                ),
              ],
            ),
          ] else
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: kAccent, foregroundColor: Colors.black),
              onPressed: () async {
                setState(() => status = 'Загрузка из облака...');
                final list = await SupaService.loadTracks();
                for (final t in list) {
                  await AudioService.instance.downloadTrack(t);
                }
                setState(() => status = 'Готово!');
              },
              child: const Text('Восстановить кэш из облака'),
            ),
          const Divider(height: 28),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: kAccent, foregroundColor: Colors.black, minimumSize: const Size.fromHeight(46)),
            onPressed: () async {
              final res = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const VkImporter()));
              if (res != null && res.isNotEmpty) impC.text = res;
            },
            icon: const Icon(Icons.login_rounded),
            label: const Text('Забрать музыку из ВК'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              final f = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['txt', 'csv']);
              if (f != null && f.files.single.path != null) {
                impC.text = await File(f.files.single.path!).readAsString();
                setState(() {});
              }
            },
            icon: const Icon(Icons.folder_open),
            label: const Text('Загрузить .txt / .csv'),
          ),
          const SizedBox(height: 8),
          TextField(controller: impC, maxLines: 4, decoration: const InputDecoration(filled: true, fillColor: kCard, hintText: 'Исполнитель - Название...')),
          const SizedBox(height: 8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: kAccentOrange, foregroundColor: Colors.black, minimumSize: const Size.fromHeight(46)),
            onPressed: () async {
              final lines = impC.text.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
              for (int i = 0; i < lines.length; i++) {
                setState(() => status = 'Скачано $i из ${lines.length}');
                final found = await yt.search.search('${lines[i]} Explicit OR Original');
                if (found.isNotEmpty) {
                  final v = found.first;
                  await AudioService.instance.downloadTrack(Track(id: v.id.value, title: v.title, author: v.author.replaceAll(' - Topic', '').trim()));
                }
              }
              setState(() => status = 'Импорт завершён!');
            },
            child: const Text('Скачать всё в кэш'),
          ),
          if (status.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(status, style: const TextStyle(color: kAccent))),
        ],
      ),
    );
  }
}

class VkImporter extends StatefulWidget {
  const VkImporter({super.key});
  @override
  State<VkImporter> createState() => _VkImporterState();
}

class _VkImporterState extends State<VkImporter> {
  late final WebViewController wc;
  @override
  void initState() {
    super.initState();
    wc = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent('Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 Chrome/120.0.0.0 Mobile Safari/537.36')
      ..loadRequest(Uri.parse('https://vk.com'));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Войдите в ВК', style: TextStyle(fontSize: 15)),
        actions: [
          TextButton(
            onPressed: () async {
              final raw = await wc.runJavaScriptReturningResult("Array.from(document.querySelectorAll('.audio_row,.AudioRow')).map(r=>(r.querySelector('.audio_row__performers,.ai_artist')?.innerText||'')+' - '+(r.querySelector('.audio_row__title_inner,.ai_title')?.innerText||'')).filter(s=>s.length>5).join('\\n')");
              var t = raw.toString();
              if (t.startsWith('"')) t = t.substring(1, t.length - 1).replaceAll(r'\n', '\n');
              if (mounted) Navigator.pop(context, t);
            },
            child: const Text('Забрать', style: TextStyle(color: kAccent, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: WebViewWidget(controller: wc),
    );
  }
}
// END
