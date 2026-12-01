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
import 'package:just_audio_android/just_audio_android.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

const Color kBg = Color(0xFF101010);
const Color kCard = Color(0xFF1C1C1E);
const Color kMiniPlayer = Color(0xFF222224);
const Color kAccent = Color(0xFFFFCC00);
const Color kAccentOrange = Color(0xFFFF7A00);

const String kSupabaseUrl = 'https://ysiwwrzopslwjfkxfwif.supabase.co';
const String kSupabaseKey = 'sb_publishable_Yf-AIZ7tSuMLQkDPBdIpHw_kZf71mph';

final YoutubeExplode yt = YoutubeExplode();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: kSupabaseUrl, anonKey: kSupabaseKey);
  await PrefsService.load();
  await AudioService.instance.init();
  runApp(const KirikkPlayApp());
}

// ==========================================
// СЕРВИСЫ И МОДЕЛИ
// ==========================================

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

  String get thumbnail => 'https://img.youtube.com/vi/$id/hqdefault.jpg';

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
  static bool isDev = false;
  static int fontStyle = 0;
  static int colorStyle = 0;
  static int stickerStyle = 0;
  static List<String> searchHistory = [];
  static List<String> likedTracksJson = [];

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    isDev = p.getBool('isDev') ?? false;
    fontStyle = p.getInt('fontStyle') ?? 0;
    colorStyle = p.getInt('colorStyle') ?? 0;
    stickerStyle = p.getInt('stickerStyle') ?? 0;
    searchHistory = p.getStringList('searchHistory') ?? [];
    likedTracksJson = p.getStringList('likedTracks') ?? [];
  }

  static Future<void> saveDev(bool v) async {
    isDev = v;
    final p = await SharedPreferences.getInstance();
    await p.setBool('isDev', v);
  }

  static Future<void> saveCustom(int f, int c, int s) async {
    fontStyle = f;
    colorStyle = c;
    stickerStyle = s;
    final p = await SharedPreferences.getInstance();
    await p.setInt('fontStyle', f);
    await p.setInt('colorStyle', c);
    await p.setInt('stickerStyle', s);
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
      req.headers['User-Agent'] = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)';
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
  static User? get user => c.auth.currentUser;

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
    return (data as List).map((e) => Track(
      id: e['track_id'],
      title: e['title'],
      author: e['author'],
    )).toList();
  }
}

class AudioService extends ChangeNotifier {
  static final AudioService instance = AudioService._();
  AudioService._();

  final AudioPlayer player = AudioPlayer();
  List<Track> queue = [];
  int currentIndex = -1;
  bool isShuffle = false;
  AndroidEqualizer? equalizer;
  final Set<String> downloading = {};
  List<Track> cachedTracks = [];

  Track? get current => (currentIndex >= 0 && currentIndex < queue.length) ? queue[currentIndex] : null;

  Future<void> init() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());

    if (player is AndroidAudioPlayer) {
      final androidPlayer = player as AndroidAudioPlayer;
      equalizer = AndroidEqualizer();
      await androidPlayer.setEqualizer(equalizer!);
    }

    cachedTracks = await CacheService.load();

    player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        next();
      }
      notifyListeners();
    });

    player.currentIndexStream.listen((idx) {
      if (idx != null && queue.isNotEmpty && queue.length - idx <= 2) {
        _fetchRelated();
      }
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
          headers: {'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)'},
        ));
      }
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
    currentIndex = isShuffle ? Random().nextInt(queue.length) : (currentIndex + 1) % queue.length;
    await _playCurrent();
  }

  Future<void> prev() async {
    if (queue.isEmpty) return;
    currentIndex = (currentIndex - 1 + queue.length) % queue.length;
    await _playCurrent();
  }

  Future<void> seek(Duration d) async {
    await player.seek(d);
  }

  Future<void> downloadTrack(Track t) async {
    if (downloading.contains(t.id) || cachedTracks.any((e) => e.id == t.id)) return;
    downloading.add(t.id);
    notifyListeners();
    try {
      final manifest = await yt.videos.streamsClient.getManifest(t.id);
      final url = manifest.audioOnly.withHighestBitrate().url.toString();
      final saved = await CacheService.download(t, url, (_) {});
      cachedTracks.insert(0, saved);
      await CacheService.save(cachedTracks);
      await SupaService.saveTrack(t);
    } catch (e) {
      debugPrint('Download Error: $e');
    } finally {
      downloading.remove(t.id);
      notifyListeners();
    }
  }

  Future<void> _fetchRelated() async {
    if (queue.isEmpty) return;
    final lastTrack = queue.last;
    try {
      final related = await yt.videos.getRelatedVideos(lastTrack.id);
      final newTracks = related.take(5).map((v) => Track(
        id: v.id.value,
        title: v.title,
        author: v.author,
      )).toList();
      queue.addAll(newTracks);
      notifyListeners();
    } catch (_) {}
  }
}

// ==========================================
// UI КОМПОНЕНТЫ
// ==========================================

class DotMatrixPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withOpacity(0.05);
    const step = 20.0;
    for (double x = 0; x < size.width; x += step) {
      for (double y = 0; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 1.5, paint);
      }
    }
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class CustomNickname extends StatelessWidget {
  final String name;
  final bool showDev;
  final double fontSize;

  const CustomNickname({super.key, required this.name, this.showDev = false, this.fontSize = 16});

  @override
  Widget build(BuildContext context) {
    String fontFam = 'sans-serif';
    FontWeight weight = FontWeight.bold;
    FontStyle style = FontStyle.normal;
    double letterSpacing = 0;

    switch (PrefsService.fontStyle) {
      case 1: fontFam = 'monospace'; break;
      case 2: fontFam = 'serif'; weight = FontWeight.w900; break;
      case 3: fontFam = 'sans-serif'; style = FontStyle.italic; break;
      case 4: fontFam = 'sans-serif'; letterSpacing = 4; break;
    }

    final stickers = ['', '👑', '⚡', '🔥', '💎', '👾', '🎧'];
    final sticker = PrefsService.stickerStyle > 0 && PrefsService.stickerStyle < stickers.length 
        ? stickers[PrefsService.stickerStyle] 
        : '';

    Color textColor = Colors.white;
    if (PrefsService.colorStyle == 0) textColor = kAccent;
    if (PrefsService.colorStyle == 1) textColor = Colors.greenAccent;
    if (PrefsService.colorStyle == 2) textColor = Colors.cyanAccent;
    if (PrefsService.colorStyle == 3) textColor = Colors.redAccent;

    Widget text = Text(
      '$name $sticker',
      style: TextStyle(
        fontSize: fontSize,
        fontFamily: fontFam,
        fontWeight: weight,
        fontStyle: style,
        letterSpacing: letterSpacing,
        color: textColor,
      ),
    );

    if (PrefsService.colorStyle == 4) {
      text = ShaderMask(
        shaderCallback: (bounds) => const LinearGradient(colors: [kAccent, Colors.pink, Colors.cyan, kAccent]).createShader(bounds),
        child: Text('$name $sticker', style: TextStyle(color: Colors.white, fontSize: fontSize, fontFamily: fontFam, fontWeight: weight, fontStyle: style, letterSpacing: letterSpacing)),
      );
    }

    if (showDev && PrefsService.isDev) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          text,
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: kAccent, borderRadius: BorderRadius.circular(4)),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('DEV', style: TextStyle(color: Colors.black, fontSize: 10, fontWeight: FontWeight.bold)),
                Icon(Icons.bolt, size: 12, color: Colors.black),
              ],
            ),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.verified, color: kAccent, size: 16),
        ],
      );
    }
    return text;
  }
}

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final svc = AudioService.instance;
    return AnimatedBuilder(
      animation: svc,
      builder: (_, __) {
        final t = svc.current;
        if (t == null) return const SizedBox.shrink();
        return GestureDetector(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FullPlayerScreen())),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: kMiniPlayer, borderRadius: BorderRadius.circular(16)),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: CachedNetworkImage(imageUrl: t.thumbnail, width: 44, height: 44, fit: BoxFit.cover),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white)),
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ArtistScreen(author: t.author))),
                            child: Text(t.author, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                          ),
                          const SizedBox(width: 6),
                          if (PrefsService.isDev)
                            const Icon(Icons.verified, color: kAccent, size: 12),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(icon: Icon(svc.player.playing ? Icons.pause : Icons.play_arrow, color: kAccent), onPressed: svc.toggle),
                IconButton(icon: const Icon(Icons.skip_next, color: Colors.white), onPressed: svc.next),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ==========================================
// ЭКРАНЫ
// ==========================================

class KirikkPlayApp extends StatelessWidget {
  const KirikkPlayApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kirikk Play',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: kBg,
        primaryColor: kAccent,
        colorScheme: const ColorScheme.dark(primary: kAccent, surface: kCard),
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
  int _idx = 0;
  final List<Widget> _screens = const [HomeScreen(), SearchScreen(), LibraryScreen(), ProfileScreen()];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: IndexedStack(index: _idx, children: _screens),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.only(bottom: 24, top: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MiniPlayer(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _navItem(0, Icons.home_filled, 'Главная'),
                _navItem(1, Icons.search, 'Поиск'),
                _navItem(2, Icons.folder_copy, 'Медиатека'),
                _navItem(3, Icons.person, 'Профиль'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _navItem(int index, IconData icon, String label) {
    final active = _idx == index;
    return GestureDetector(
      onTap: () => setState(() => _idx = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(color: active ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(20)),
        child: Row(
          children: [
            Icon(icon, color: active ? Colors.black : Colors.white54, size: 24),
            if (active) ...[
              const SizedBox(width: 6),
              Text(label, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 12)),
            ]
          ],
        ),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _loadingWave = false;

  Future<void> _startWave() async {
    setState(() => _loadingWave = true);
    try {
      final baseQuery = PrefsService.searchHistory.isNotEmpty ? PrefsService.searchHistory[Random().nextInt(PrefsService.searchHistory.length)] : 'Популярная музыка 2024';
      final raw = await yt.search.search('$baseQuery микстейп');
      final tracks = <Track>[];
      for (final v in raw) {
        tracks.add(Track(id: v.id.value, title: v.title, author: v.author));
        if (tracks.length >= 15) break;
      }
      if (tracks.isNotEmpty) AudioService.instance.playQueue(tracks, 0);
    } catch (e) {
      debugPrint('Wave error: $e');
    } finally {
      if (mounted) setState(() => _loadingWave = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: DotMatrixPainter())),
          Positioned(
            top: -100, left: -50, right: -50, height: 400,
            child: Container(
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [kAccentOrange.withOpacity(0.4), Colors.transparent])),
            ),
          ),
          SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 40),
                Center(
                  child: Column(
                    children: [
                      const Text('МОЯ ВОЛНА', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, letterSpacing: 4, color: Colors.white)),
                      const SizedBox(height: 8),
                      const Text('Поток по твоим трекам • Без цензуры', style: TextStyle(color: Colors.white54)),
                      const SizedBox(height: 24),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: kAccent, foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30))),
                        icon: _loadingWave ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2)) : const Icon(Icons.play_arrow),
                        label: Text(_loadingWave ? 'Загрузка...' : 'Моя волна', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        onPressed: _loadingWave ? null : _startWave,
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white24), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
                        icon: const Icon(Icons.settings, size: 16),
                        label: const Text('Настроить'),
                        onPressed: () {
                          showModalBottomSheet(context: context, backgroundColor: kCard, builder: (_) => const _WaveSettingsModal());
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 40),
                const Text('Быстрый доступ', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
                const SizedBox(height: 16),
                SizedBox(
                  height: 140,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _quickCard('Мне нравится', Icons.favorite, Colors.pinkAccent),
                      _quickCard('Скачанное', Icons.download_done, Colors.blueAccent),
                      _quickCard('Микс дня', Icons.auto_awesome, kAccentOrange),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickCard(String title, IconData icon, Color color) {
    return Container(
      width: 140,
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(icon, color: color, size: 32),
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        ],
      ),
    );
  }
}

class _WaveSettingsModal extends StatefulWidget {
  const _WaveSettingsModal();
  @override
  State<_WaveSettingsModal> createState() => _WaveSettingsModalState();
}

class _WaveSettingsModalState extends State<_WaveSettingsModal> {
  String _mood = 'Любое';
  String _lang = 'Всё';

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Настроить Мою волну', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 20),
          const Text('Настроение', style: TextStyle(color: Colors.white54)),
          Wrap(
            spacing: 8,
            children: ['Любое', 'Бодрое', 'Спокойное', 'Грустное'].map((m) => ChoiceChip(
              label: Text(m), selected: _mood == m, onSelected: (v) => setState(() => _mood = m),
            )).toList(),
          ),
          const SizedBox(height: 20),
          const Text('Язык', style: TextStyle(color: Colors.white54)),
          Wrap(
            spacing: 8,
            children: ['Всё', 'Русское', 'Зарубежное'].map((l) => ChoiceChip(
              label: Text(l), selected: _lang == l, onSelected: (v) => setState(() => _lang = l),
            )).toList(),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: kAccent, foregroundColor: Colors.black),
              onPressed: () => Navigator.pop(context),
              child: const Text('Применить'),
            ),
          )
        ],
      ),
    );
  }
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final ctrl = TextEditingController();
  bool _uncensored = true;
  bool _loading = false;
  List<Track> _results = [];

  Future<void> _search() async {
    final q = ctrl.text.trim();
    if (q.isEmpty) return;
    PrefsService.addHistory(q);
    setState(() => _loading = true);
    final query = _uncensored ? '$q Explicit Original' : q;
    try {
      final raw = await yt.search.search(query);
      final list = <Track>[];
      for (final v in raw) {
        if (_uncensored) {
          final t = v.title.toLowerCase();
          if (t.contains('clean') || t.contains('radio edit') || t.contains('censored') || t.contains('зацензурено')) continue;
        }
        list.add(Track(id: v.id.value, title: v.title, author: v.author));
        if (list.length > 20) break;
      }
      setState(() => _results = list);
    } catch (e) {
      debugPrint('Search error: $e');
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(30)),
                    child: TextField(
                      controller: ctrl,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(border: InputBorder.none, hintText: 'Треки, артисты, альбомы', hintStyle: TextStyle(color: Colors.white54)),
                      onSubmitted: (_) => _search(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                GestureDetector(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen())),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(20)),
                    child: CustomNickname(name: 'Юзер', showDev: true, fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('Без цензуры (Оригинал)'),
                  selected: _uncensored,
                  onSelected: (v) => setState(() => _uncensored = v),
                  selectedColor: kAccent,
                  labelStyle: TextStyle(color: _uncensored ? Colors.black : Colors.white),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('С цензурой'),
                  selected: !_uncensored,
                  onSelected: (v) => setState(() => _uncensored = !v),
                  selectedColor: kAccent,
                  labelStyle: TextStyle(color: !_uncensored ? Colors.black : Colors.white),
                ),
              ],
            ),
          ),
          if (_loading) const LinearProgressIndicator(color: kAccent),
          Expanded(
            child: _results.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      const Text('История поиска', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                      ...PrefsService.searchHistory.map((h) => ListTile(
                        leading: const Icon(Icons.history),
                        title: Text(h, style: const TextStyle(color: Colors.white)),
                        trailing: const Icon(Icons.close, size: 18),
                      )),
                    ],
                  )
                : ListView.builder(
                    itemCount: _results.length,
                    itemBuilder: (_, i) {
                      final t = _results[i];
                      return ListTile(
                        leading: CachedNetworkImage(imageUrl: t.thumbnail, width: 48, height: 48, fit: BoxFit.cover),
                        title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white)),
                        subtitle: Text(t.author, maxLines: 1, overflow: TextOverflow.ellipsis),
                        onTap: () => AudioService.instance.playQueue(_results, i),
                        trailing: IconButton(icon: const Icon(Icons.download, color: kAccent), onPressed: () => AudioService.instance.downloadTrack(t)),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final svc = AudioService.instance;
    return SafeArea(
      child: AnimatedBuilder(
        animation: svc,
        builder: (_, __) {
          if (svc.cachedTracks.isEmpty) return const Center(child: Text('Кэш пуст', style: TextStyle(color: Colors.white54)));
          return ListView.builder(
            itemCount: svc.cachedTracks.length,
            itemBuilder: (_, i) {
              final t = svc.cachedTracks[i];
              return ListTile(
                leading: CachedNetworkImage(imageUrl: t.thumbnail, width: 48, height: 48, fit: BoxFit.cover),
                title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white)),
                subtitle: Text(t.author),
                onTap: () => svc.playQueue(svc.cachedTracks, i),
              );
            },
          );
        },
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
  int _tapCount = 0;
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _importCtrl = TextEditingController();
  User? _user;
  
  bool _isImporting = false;
  int _importDone = 0;
  int _importTotal = 0;

  @override
  void initState() {
    super.initState();
    _user = SupaService.user;
    Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (mounted) setState(() => _user = data.session?.user);
    });
  }

  void _handleTitleTap() {
    _tapCount++;
    if (_tapCount >= 5) {
      _tapCount = 0;
      _showDevCodeDialog();
    }
  }

  void _showDevCodeDialog() {
    final c = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kCard,
        title: const Text('Секретный код'),
        content: TextField(controller: c, decoration: const InputDecoration(hintText: 'Введите код'), style: const TextStyle(color: Colors.white)),
        actions: [
          TextButton(
            onPressed: () async {
              if (c.text == 'KIRIKKDEV') {
                await PrefsService.saveDev(true);
                setState(() {});
              }
              Navigator.pop(ctx);
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _signIn() async {
    try {
      await Supabase.instance.client.auth.signInWithPassword(email: _emailCtrl.text.trim(), password: _passCtrl.text);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ошибка: $e')));
    }
  }

  Future<void> _signUp() async {
    try {
      await Supabase.instance.client.auth.signUp(email: _emailCtrl.text.trim(), password: _passCtrl.text);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Проверьте почту')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ошибка: $e')));
    }
  }

  Future<void> _exportJson() async {
    try {
      final tracks = await CacheService.load();
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/kirikk_export.json');
      await file.writeAsString(jsonEncode(tracks.map((e) => e.toJson()).toList()));
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Сохранено: ${file.path}')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ошибка экспорта: $e')));
    }
  }

  Future<void> _runImport() async {
    final lines = _importCtrl.text.split('\n');
    final tracksToSearch = <Track>[];
    for (var line in lines) {
      if (line.contains(' - ')) {
        final parts = line.split(' - ');
        if (parts.length >= 2) {
          tracksToSearch.add(Track(id: '', title: parts[1].trim(), author: parts[0].trim()));
        }
      }
    }
    
    if (tracksToSearch.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Список пуст или неверный формат')));
      return;
    }

    setState(() {
      _isImporting = true;
      _importDone = 0;
      _importTotal = tracksToSearch.length;
    });

    for (var i = 0; i < tracksToSearch.length; i++) {
      final t = tracksToSearch[i];
      try {
        final raw = await yt.search.search('${t.author} ${t.title} Explicit Original');
        if (raw.isNotEmpty) {
          final v = raw.first;
          final found = Track(id: v.id.value, title: v.title, author: v.author);
          await AudioService.instance.downloadTrack(found);
        }
      } catch (_) {}
      if (mounted) setState(() => _importDone = i + 1);
    }

    if (mounted) {
      setState(() => _isImporting = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Импорт завершен!')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDev = PrefsService.isDev;
    final name = _user?.email?.split('@').first ?? 'Гость';

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GestureDetector(
            onTap: _handleTitleTap,
            child: const Center(child: Text('Kirikk Play', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white))),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              const CircleAvatar(radius: 30, backgroundColor: kCard, child: Icon(Icons.person, size: 30)),
              const SizedBox(width: 16),
              CustomNickname(name: name, showDev: true, fontSize: 22),
            ],
          ),
          const SizedBox(height: 24),
          if (isDev) _buildDevPanel(),
          const Divider(color: Colors.white12),
          if (_user == null) ...[
            TextField(controller: _emailCtrl, decoration: const InputDecoration(hintText: 'Email'), style: const TextStyle(color: Colors.white)),
            const SizedBox(height: 8),
            TextField(controller: _passCtrl, obscureText: true, decoration: const InputDecoration(hintText: 'Пароль'), style: const TextStyle(color: Colors.white)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: ElevatedButton(onPressed: _signIn, child: const Text('Войти'))),
                const SizedBox(width: 8),
                Expanded(child: OutlinedButton(onPressed: _signUp, child: const Text('Регистрация'))),
              ],
            ),
          ] else ...[
            Text('Вы вошли как ${_user!.email}', style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 8),
            ElevatedButton(onPressed: () async {
              final t = await SupaService.loadTracks();
              if (!mounted) return;
              _importCtrl.text = t.map((e) => '${e.author} - ${e.title}').join('\n');
            }, child: const Text('Восстановить из облака')),
          ],
          const SizedBox(height: 24),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: kAccent, foregroundColor: Colors.black),
            icon: const Icon(Icons.music_note),
            label: const Text('TuneMyMusic (встроенный)'),
            onPressed: () async {
              final res = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const TuneMyMusicScreen()));
              if (res != null) _importCtrl.text = res;
            },
          ),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.white24, foregroundColor: Colors.white),
            icon: const Icon(Icons.music_note),
            label: const Text('Забрать музыку из ВК'),
            onPressed: () async {
              final res = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const VKImportScreen()));
              if (res != null) _importCtrl.text = res;
            },
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.file_open),
            label: const Text('Загрузить .txt / .csv'),
            onPressed: () async {
              final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['txt', 'csv']);
              if (r != null && r.files.first.path != null) {
                _importCtrl.text = await File(r.files.first.path!).readAsString();
              }
            },
          ),
          const SizedBox(height: 12),
          TextField(controller: _importCtrl, maxLines: 5, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(hintText: 'Исполнитель - Название', border: OutlineInputBorder())),
          const SizedBox(height: 8),
          if (_isImporting) ...[
            LinearProgressIndicator(value: _importTotal > 0 ? _importDone / _importTotal : 0, color: kAccent),
            const SizedBox(height: 8),
            Text('Скачано $_importDone из $_importTotal', style: const TextStyle(color: Colors.white70)),
          ] else
            ElevatedButton(
              onPressed: _runImport, 
              child: const Text('Начать импорт')
            ),
        ],
      ),
    );
  }

  Widget _buildDevPanel() {
    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(16), border: Border.all(color: kAccent)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('DEV НАСТРОЙКИ', style: TextStyle(color: kAccent, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text('В кэше: ${AudioService.instance.cachedTracks.length} треков', style: const TextStyle(color: Colors.white54, fontSize: 12)),
          const SizedBox(height: 12),
          const Text('Шрифт', style: TextStyle(color: Colors.white54, fontSize: 12)),
          Wrap(
            spacing: 8,
            children: List.generate(5, (i) => ActionChip(
              label: Text(['Обычный', 'Моно', 'Жирный', 'Курсив', 'Разреженный'][i]),
              onPressed: () async {
                await PrefsService.saveCustom(i, PrefsService.colorStyle, PrefsService.stickerStyle);
                setState(() {});
              },
            )),
          ),
          const SizedBox(height: 12),
          const Text('Цвет', style: TextStyle(color: Colors.white54, fontSize: 12)),
          Wrap(
            spacing: 8,
            children: [
              _colorDot(0, kAccent), _colorDot(1, Colors.greenAccent), _colorDot(2, Colors.cyanAccent), _colorDot(3, Colors.redAccent),
              GestureDetector(
                onTap: () async {
                  await PrefsService.saveCustom(PrefsService.fontStyle, 4, PrefsService.stickerStyle);
                  setState(() {});
                },
                child: const CircleAvatar(backgroundColor: Colors.pink),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text('Стикер', style: TextStyle(color: Colors.white54, fontSize: 12)),
          Wrap(
            spacing: 8,
            children: ['', '👑', '⚡', '🔥', '💎', '👾', '🎧'].asMap().entries.map((e) => ActionChip(
              label: Text(e.value.isEmpty ? 'Нет' : e.value),
              onPressed: () async {
                await PrefsService.saveCustom(PrefsService.fontStyle, PrefsService.colorStyle, e.key);
                setState(() {});
              },
            )).toList(),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black),
            icon: const Icon(Icons.save),
            label: const Text('Экспорт базы в JSON'),
            onPressed: _exportJson,
          )
        ],
      ),
    );
  }

  Widget _colorDot(int index, Color c) {
    return GestureDetector(
      onTap: () async {
        await PrefsService.saveCustom(PrefsService.fontStyle, index, PrefsService.stickerStyle);
        setState(() {});
      },
      child: CircleAvatar(backgroundColor: c, radius: 12),
    );
  }
}

class ArtistScreen extends StatefulWidget {
  final String author;
  const ArtistScreen({super.key, required this.author});
  @override
  State<ArtistScreen> createState() => _ArtistScreenState();
}

class _ArtistScreenState extends State<ArtistScreen> {
  List<Track> _tracks = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadTop();
  }

  Future<void> _loadTop() async {
    try {
      final raw = await yt.search.search('${widget.author} top tracks');
      final list = <Track>[];
      for (final v in raw) {
        list.add(Track(id: v.id.value, title: v.title, author: v.author));
        if (list.length >= 10) break;
      }
      setState(() => _tracks = list);
    } catch (_) {} finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0),
      body: Column(
        children: [
          const Center(child: CircleAvatar(radius: 60, backgroundColor: kCard, child: Icon(Icons.person, size: 60))),
          const SizedBox(height: 16),
          Text(widget.author, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: kAccent, foregroundColor: Colors.black, shape: const StadiumBorder()),
            onPressed: () {
              if (_tracks.isNotEmpty) AudioService.instance.playQueue(_tracks, 0);
            },
            child: const Text('▶ Слушать популярное'),
          ),
          const SizedBox(height: 20),
          Expanded(
            child: _loading 
              ? const Center(child: CircularProgressIndicator(color: kAccent))
              : ListView.builder(
                  itemCount: _tracks.length,
                  itemBuilder: (_, i) {
                    final t = _tracks[i];
                    return ListTile(
                      leading: CachedNetworkImage(imageUrl: t.thumbnail, width: 48, height: 48, fit: BoxFit.cover),
                      title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                      onTap: () => AudioService.instance.playQueue(_tracks, i),
                    );
                  },
                ),
          )
        ],
      ),
    );
  }
}

class FullPlayerScreen extends StatefulWidget {
  const FullPlayerScreen({super.key});
  @override
  State<FullPlayerScreen> createState() => _FullPlayerScreenState();
}

class _FullPlayerScreenState extends State<FullPlayerScreen> {
  bool _showLyrics = false;
  String _lyrics = 'Текст загружается...';

  @override
  void initState() {
    super.initState();
    _loadLyrics();
  }

  Future<void> _loadLyrics() async {
    final t = AudioService.instance.current;
    if (t == null) return;
    try {
      final q = Uri.parse('https://api.lyrics.ovh/v1/${Uri.encodeComponent(t.author)}/${Uri.encodeComponent(t.title)}');
      final resp = await http.get(q);
      if (resp.statusCode == 200) {
        setState(() => _lyrics = jsonDecode(resp.body)['lyrics'] ?? 'Текст не найден');
      } else {
        setState(() => _lyrics = 'Текст не найден');
      }
    } catch (_) {
      setState(() => _lyrics = 'Ошибка загрузки текста');
    }
  }

  @override
  Widget build(BuildContext context) {
    final svc = AudioService.instance;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(icon: const Icon(Icons.keyboard_arrow_down, size: 32), onPressed: () => Navigator.pop(context)),
        actions: [
          IconButton(icon: const Icon(Icons.tune), onPressed: () => _showEqualizer(context))
        ],
      ),
      body: AnimatedBuilder(
        animation: svc,
        builder: (_, __) {
          final t = svc.current;
          if (t == null) return const SizedBox();
          return Column(
            children: [
              const Spacer(),
              // КРУПНАЯ ОБЛОЖКА ИЛИ ТЕКСТ
              if (!_showLyrics)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: CachedNetworkImage(imageUrl: t.thumbnail, fit: BoxFit.cover),
                  ),
                )
              else
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(32),
                    child: Text(_lyrics, style: const TextStyle(fontSize: 18, height: 1.5, color: Colors.white70)),
                  ),
                ),
              const Spacer(),
              
              // ИНФО О ТРЕКЕ
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  children: [
                    if (_showLyrics) // Уменьшенная обложка рядом с текстом
                      Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: CachedNetworkImage(imageUrl: t.thumbnail, width: 50, height: 50, fit: BoxFit.cover),
                        ),
                      ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
                          GestureDetector(
                            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ArtistScreen(author: t.author))),
                            child: Text(t.author, style: const TextStyle(color: Colors.white54, fontSize: 16)),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(PrefsService.isLiked(t) ? Icons.favorite : Icons.favorite_border, color: kAccent), 
                      onPressed: () {
                        PrefsService.toggleLike(t);
                        setState(() {});
                      }
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              
              // ПОЛОСА ПЕРЕМОТКИ
              SliderTheme(
                data: SliderTheme.of(context).copyWith(activeTrackColor: kAccent, inactiveTrackColor: Colors.white12, thumbColor: kAccent),
                child: Slider(
                  value: svc.player.position.inSeconds.toDouble(),
                  max: svc.player.duration?.inSeconds.toDouble() ?? 1.0,
                  onChanged: (v) => svc.seek(Duration(seconds: v.toInt())),
                ),
              ),
              
              // КНОПКИ УПРАВЛЕНИЯ
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(icon: const Icon(Icons.shuffle), color: svc.isShuffle ? kAccent : Colors.white, onPressed: () { setState(() { svc.isShuffle = !svc.isShuffle; }); }),
                  IconButton(icon: const Icon(Icons.skip_previous, size: 36), onPressed: svc.prev),
                  Container(
                    decoration: const BoxDecoration(color: kAccent, shape: BoxShape.circle),
                    child: IconButton(icon: Icon(svc.player.playing ? Icons.pause : Icons.play_arrow, size: 40, color: Colors.black), onPressed: svc.toggle),
                  ),
                  IconButton(icon: const Icon(Icons.skip_next, size: 36), onPressed: svc.next),
                  IconButton(icon: const Icon(Icons.repeat), onPressed: () {}),
                ],
              ),
              const SizedBox(height: 30),
              
              // НИЖНЯЯ ПАНЕЛЬ
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  IconButton(icon: const Icon(Icons.queue_music), onPressed: () {}),
                  IconButton(
                    icon: Icon(_showLyrics ? Icons.image : Icons.text_fields, color: kAccent),
                    onPressed: () => setState(() => _showLyrics = !_showLyrics),
                  ),
                  IconButton(icon: const Icon(Icons.download), onPressed: () => svc.downloadTrack(t)),
                ],
              ),
              const SizedBox(height: 40),
            ],
          );
        },
      ),
    );
  }

  void _showEqualizer(BuildContext context) {
    final eq = AudioService.instance.equalizer;
    if (eq == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Эквалайзер доступен только на Android')));
      return;
    }
    showModalBottomSheet(context: context, backgroundColor: kCard, isScrollControlled: true, builder: (_) => _EqualizerUI(eq: eq));
  }
}

class _EqualizerUI extends StatefulWidget {
  final AndroidEqualizer eq;
  const _EqualizerUI({required this.eq});
  @override
  State<_EqualizerUI> createState() => _EqualizerUIState();
}

class _EqualizerUIState extends State<_EqualizerUI> {
  bool _enabled = false;
  List<double> _gains = [0, 0, 0, 0, 0];

  @override
  void initState() {
    super.initState();
    _loadPreset('Обычный');
  }

  Future<void> _loadPreset(String preset) async {
    switch (preset) {
      case 'Супер Бас': _gains = [6.0, 4.0, 0.0, -2.0, -4.0]; break;
      case 'Рок': _gains = [4.0, 2.0, -2.0, 2.0, 4.0]; break;
      case 'Поп': _gains = [-2.0, 0.0, 2.0, 4.0, 2.0]; break;
      case 'Вокал': _gains = [-4.0, 0.0, 4.0, 2.0, 0.0]; break;
      default: _gains = [0.0, 0.0, 0.0, 0.0, 0.0];
    }
    setState(() {});
    try {
      final params = await widget.eq.parameters;
      for (var i = 0; i < params.bands.length && i < _gains.length; i++) {
        await params.bands[i].setGain(_gains[i]);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      height: 400,
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Эквалайзер', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              Switch(
                value: _enabled, activeColor: kAccent,
                onChanged: (v) async {
                  setState(() => _enabled = v);
                  try {
                    final params = await widget.eq.parameters;
                    await params.setEnabled(v);
                  } catch (_) {}
                },
              ),
            ],
          ),
          const SizedBox(height: 20),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(5, (i) {
                final labels = ['60Hz', '230Hz', '910Hz', '3kHz', '14kHz'];
                return Column(
                  children: [
                    Text('${_gains[i].toInt()}dB', style: const TextStyle(color: kAccent, fontSize: 12)),
                    Expanded(
                      child: RotatedBox(
                        quarterTurns: -1,
                        child: Slider(
                          value: _gains[i], min: -10, max: 10, activeColor: kAccent,
                          onChanged: _enabled ? (v) async {
                            setState(() => _gains[i] = v);
                            try {
                              final params = await widget.eq.parameters;
                              await params.bands[i].setGain(v);
                            } catch (_) {}
                          } : null,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(labels[i], style: const TextStyle(color: Colors.white54, fontSize: 10)),
                  ],
                );
              }),
            ),
          ),
          Wrap(
            spacing: 8,
            children: ['Обычный', 'Супер Бас', 'Рок', 'Поп', 'Вокал'].map((p) => ActionChip(
              label: Text(p),
              onPressed: _enabled ? () => _loadPreset(p) : null,
            )).toList(),
          ),
        ],
      ),
    );
  }
}

class VKImportScreen extends StatefulWidget {
  const VKImportScreen({super.key});
  @override
  State<VKImportScreen> createState() => _VKImportScreenState();
}

class _VKImportScreenState extends State<VKImportScreen> {
  late final WebViewController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel('FlutterBridge', onMessageReceived: (msg) {
        final lines = msg.message.split('\n');
        final List<String> tracks = [];
        final reg = RegExp(r'^(.+?)\s*[-–]\s*(.+)$');
        for (var line in lines) {
          final match = reg.firstMatch(line.trim());
          if (match != null) {
            final artist = match.group(1)!.trim();
            final title = match.group(2)!.trim();
            if (artist.length > 1 && title.length > 1 && !line.contains('ВКонтакте')) {
              tracks.add('$artist - $title');
            }
          }
        }
        Navigator.pop(context, tracks.toSet().join('\n'));
      })
      ..loadRequest(Uri.parse('https://m.vk.com/audio'));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Музыка ВКонтакте'),
        actions: [
          IconButton(
            icon: const Icon(Icons.download_done, color: kAccent),
            onPressed: () async {
              await _ctrl.runJavaScript('FlutterBridge.postMessage(document.body.innerText);');
            },
          )
        ],
      ),
      body: WebViewWidget(controller: _ctrl),
    );
  }
}

class TuneMyMusicScreen extends StatefulWidget {
  const TuneMyMusicScreen({super.key});
  @override
  State<TuneMyMusicScreen> createState() => _TuneMyMusicScreenState();
}

class _TuneMyMusicScreenState extends State<TuneMyMusicScreen> {
  late final WebViewController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel('FlutterBridge', onMessageReceived: (msg) {
        Navigator.pop(context, msg.message);
      })
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            _ctrl.runJavaScript('''
              (function() {
                if (window.__mmBridgeInstalled) return;
                window.__mmBridgeInstalled = true;
                var origCreate = URL.createObjectURL;
                URL.createObjectURL = function(blob) {
                  var url = origCreate.call(URL, blob);
                  var reader = new FileReader();
                  reader.onload = function() { FlutterBridge.postMessage(String(reader.result)); };
                  reader.readAsText(blob);
                  return url;
                };
                var origClick = HTMLAnchorElement.prototype.click;
                HTMLAnchorElement.prototype.click = function() {
                  var href = this.href || '';
                  if (href.indexOf('data:') === 0) {
                    var idx = href.indexOf(',');
                    if (idx > 0) FlutterBridge.postMessage(decodeURIComponent(href.substring(idx + 1)));
                  }
                  return origClick.call(this);
                };
              })();
            ''');
          },
          onNavigationRequest: (req) {
            final url = req.url.toLowerCase();
            if (url.endsWith('.txt') || url.endsWith('.csv')) {
              Navigator.pop(context, 'Файл перехвачен по ссылке (требуется ручной импорт)');
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse('https://www.tunemymusic.com/ru/transfer'));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('TuneMyMusic')),
      body: WebViewWidget(controller: _ctrl),
    );
  }
}
