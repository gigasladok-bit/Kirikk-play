import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

const Color kBg = Color(0xFF101010);
const Color kCard = Color(0xFF1C1C1E);
const Color kNavBg = Color(0xFF222224);
const Color kAccent = Color(0xFFFFCC00);
const Color kAccentOrange = Color(0xFFFF7A00);

final YoutubeExplode yt = YoutubeExplode();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AudioService.instance.init();
  runApp(const KirikkPlayApp());
}

// ==========================================
// МОДЕЛИ И СЕРВИСЫ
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
  static List<String> searchHistory = [];

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    searchHistory = p.getStringList('searchHistory') ?? [];
  }

  static Future<void> addHistory(String q) async {
    if (q.isEmpty) return;
    searchHistory.remove(q);
    searchHistory.insert(0, q);
    if (searchHistory.length > 10) searchHistory.removeLast();
    final p = await SharedPreferences.getInstance();
    await p.setStringList('searchHistory', searchHistory);
  }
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

class AudioService extends ChangeNotifier {
  static final AudioService instance = AudioService._();
  AudioService._();

  final AudioPlayer player = AudioPlayer();
  List<Track> queue = [];
  int currentIndex = -1;
  bool isShuffle = false;
  final Set<String> downloading = {};
  List<Track> cachedTracks = [];

  Track? get current => (currentIndex >= 0 && currentIndex < queue.length) ? queue[currentIndex] : null;

  Future<void> init() async {
    await PrefsService.load();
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
    } catch (e) {
      debugPrint('Download Error: $e');
    } finally {
      downloading.remove(t.id);
      notifyListeners();
    }
  }
}

// ==========================================
// UI КОМПОНЕНТЫ
// ==========================================

class DotMatrixPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withOpacity(0.06);
    const step = 16.0;
    for (double x = 0; x < size.width; x += step) {
      for (double y = 0; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 1.2, paint);
      }
    }
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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
        
        final pos = svc.player.position.inMilliseconds.toDouble();
        final dur = svc.player.duration?.inMilliseconds.toDouble() ?? 1.0;

        return GestureDetector(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FullPlayerScreen())),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: kNavBg, borderRadius: BorderRadius.circular(16)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                  child: LinearProgressIndicator(
                    value: dur > 0 ? pos / dur : 0,
                    backgroundColor: Colors.transparent,
                    valueColor: const AlwaysStoppedAnimation<Color>(kAccent),
                    minHeight: 2,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: CachedNetworkImage(imageUrl: t.thumbnail, width: 40, height: 40, fit: BoxFit.cover),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white)),
                            Text(t.author, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                          ],
                        ),
                      ),
                      IconButton(icon: Icon(svc.player.playing ? Icons.pause : Icons.play_arrow, color: kAccent), onPressed: svc.toggle),
                      IconButton(icon: const Icon(Icons.skip_next, color: Colors.white), onPressed: svc.next),
                    ],
                  ),
                ),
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
  final List<Widget> _screens = const [HomeScreen(), SearchScreen(), LibraryScreen()];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: IndexedStack(index: _idx, children: _screens),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.only(bottom: 20, top: 4),
        color: Colors.transparent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MiniPlayer(),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: kNavBg,
                borderRadius: BorderRadius.circular(30),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _navItem(0, Icons.home_outlined, Icons.home),
                  _navItem(1, Icons.search, Icons.search),
                  _navItem(2, Icons.library_music_outlined, Icons.library_music),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _navItem(int index, IconData icon, IconData activeIcon) {
    final active = _idx == index;
    return GestureDetector(
      onTap: () => setState(() => _idx = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: EdgeInsets.symmetric(horizontal: active ? 20 : 16, vertical: 12),
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Icon(
          active ? activeIcon : icon,
          color: active ? Colors.black : Colors.white70,
          size: 26,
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
            top: -150, left: -50, right: -50, height: 500,
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [kAccentOrange.withOpacity(0.3), Colors.transparent]),
              ),
            ),
          ),
          SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 20),
                GestureDetector(
                  onTap: _loadingWave ? null : _startWave,
                  child: Row(
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                        child: _loadingWave 
                            ? const Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator(color: Colors.black))
                            : const Icon(Icons.play_arrow, color: Colors.black, size: 36),
                      ),
                      const SizedBox(width: 16),
                      const Expanded(
                        child: Text('Рекомендации', style: TextStyle(fontSize: 34, fontWeight: FontWeight.bold, color: Colors.white)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Padding(
                  padding: EdgeInsets.only(left: 76),
                  child: Text('Вечерний поток по твоим трекам', style: TextStyle(color: Colors.white70, fontSize: 16)),
                ),
                const SizedBox(height: 40),
                const Text('Быстрый доступ', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
                const SizedBox(height: 16),
                SizedBox(
                  height: 180,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _quickCard('Мне нравится', 'Любимые треки', Icons.favorite, kAccentOrange),
                      _quickCard('Скачанное', '${AudioService.instance.cachedTracks.length} треков', Icons.download_done, Colors.blueAccent),
                      _quickCard('Микс дня', 'Для тебя', Icons.auto_awesome, Colors.purpleAccent),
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

  Widget _quickCard(String title, String subtitle, IconData icon, Color color) {
    return Container(
      width: 150,
      margin: const EdgeInsets.only(right: 12),
      decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Center(child: Icon(icon, color: color, size: 50))),
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 4),
                Text(subtitle, style: const TextStyle(color: Colors.white54, fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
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
                const Text('Поиск', style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white)),
                const Spacer(),
                const CircleAvatar(backgroundColor: kCard, radius: 20, child: Icon(Icons.person, color: Colors.white)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(16)),
              child: TextField(
                controller: ctrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  border: InputBorder.none, 
                  hintText: 'Треки, артисты, альбомы', 
                  hintStyle: TextStyle(color: Colors.white54),
                  icon: Icon(Icons.search, color: Colors.white54),
                ),
                onSubmitted: (_) => _search(),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('Без цензуры'),
                  selected: _uncensored,
                  onSelected: (v) => setState(() => _uncensored = v),
                  selectedColor: kAccent,
                  labelStyle: TextStyle(color: _uncensored ? Colors.black : Colors.white),
                  backgroundColor: kCard,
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
                      const Text('История поиска', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
                      const SizedBox(height: 8),
                      ...PrefsService.searchHistory.map((h) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.history, color: Colors.white54),
                        title: Text(h, style: const TextStyle(color: Colors.white)),
                      )),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 100),
                    itemCount: _results.length,
                    itemBuilder: (_, i) {
                      final t = _results[i];
                      return ListTile(
                        leading: CachedNetworkImage(imageUrl: t.thumbnail, width: 50, height: 50, fit: BoxFit.cover),
                        title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white)),
                        subtitle: Text(t.author, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white54)),
                        onTap: () => AudioService.instance.playQueue(_results, i),
                        trailing: IconButton(
                          icon: AudioService.instance.downloading.contains(t.id) 
                              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: kAccent))
                              : const Icon(Icons.download, color: kAccent), 
                          onPressed: () => AudioService.instance.downloadTrack(t)
                        ),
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
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text('Медиатека', style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
              Expanded(
                child: svc.cachedTracks.isEmpty 
                  ? const Center(child: Text('Кэш пуст', style: TextStyle(color: Colors.white54)))
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 100),
                      itemCount: svc.cachedTracks.length,
                      itemBuilder: (_, i) {
                        final t = svc.cachedTracks[i];
                        return ListTile(
                          leading: CachedNetworkImage(imageUrl: t.thumbnail, width: 50, height: 50, fit: BoxFit.cover),
                          title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white)),
                          subtitle: Text(t.author, style: const TextStyle(color: Colors.white54)),
                          onTap: () => svc.playQueue(svc.cachedTracks, i),
                        );
                      },
                    ),
              ),
            ],
          );
        },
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
      backgroundColor: _showLyrics ? Colors.black : kBg,
      body: AnimatedBuilder(
        animation: svc,
        builder: (_, __) {
          final t = svc.current;
          if (t == null) return const SizedBox();
          
          final maxVal = svc.player.duration?.inSeconds.toDouble() ?? 1.0;
          final curVal = svc.player.position.inSeconds.toDouble().clamp(0.0, maxVal).toDouble();

          return SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      IconButton(icon: const Icon(Icons.keyboard_arrow_down, size: 32, color: Colors.white), onPressed: () => Navigator.pop(context)),
                      const Spacer(),
                      Column(
                        children: [
                          const Text('Играет из плейлиста', style: TextStyle(color: Colors.white54, fontSize: 12)),
                          Text(_showLyrics ? 'Текст песни' : 'Kirikk Play', style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      const Spacer(),
                      IconButton(icon: const Icon(Icons.more_horiz, color: Colors.white), onPressed: () {}),
                    ],
                  ),
                ),
                
                const Spacer(),
                
                if (!_showLyrics)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: CachedNetworkImage(imageUrl: t.thumbnail, fit: BoxFit.cover),
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 20),
                          Text(_lyrics, style: const TextStyle(fontSize: 24, height: 1.4, color: Colors.white, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 100),
                        ],
                      ),
                    ),
                  ),
                
                const Spacer(),
                
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    children: [
                      if (_showLyrics)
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
                            Text(t.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                            Text(t.author, style: const TextStyle(color: Colors.white70, fontSize: 16)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                
                const SizedBox(height: 20),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: Colors.white, 
                    inactiveTrackColor: Colors.white24, 
                    thumbColor: Colors.white,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                    trackHeight: 4,
                  ),
                  child: Slider(
                    value: curVal,
                    max: maxVal,
                    onChanged: (v) => svc.seek(Duration(seconds: v.toInt())),
                  ),
                ),
                
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_formatDuration(svc.player.position), style: const TextStyle(color: Colors.white54, fontSize: 12)),
                      Text(_formatDuration(svc.player.duration ?? Duration.zero), style: const TextStyle(color: Colors.white54, fontSize: 12)),
                    ],
                  ),
                ),
                
                const SizedBox(height: 10),
                
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    IconButton(icon: const Icon(Icons.shuffle), color: Colors.white54, onPressed: () { setState(() { svc.isShuffle = !svc.isShuffle; }); }),
                    IconButton(icon: const Icon(Icons.skip_previous, size: 40, color: Colors.white), onPressed: svc.prev),
                    Container(
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.transparent),
                      child: IconButton(icon: Icon(svc.player.playing ? Icons.pause : Icons.play_arrow, size: 64, color: Colors.white), onPressed: svc.toggle),
                    ),
                    IconButton(icon: const Icon(Icons.skip_next, size: 40, color: Colors.white), onPressed: svc.next),
                    IconButton(icon: const Icon(Icons.repeat), color: Colors.white54, onPressed: () {}),
                  ],
                ),
                
                const SizedBox(height: 20),
                
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(12)),
                        child: Row(
                          children: [
                            const Icon(Icons.tune, color: Colors.white54, size: 20),
                            const SizedBox(width: 8),
                            const Icon(Icons.list, color: Colors.white54, size: 20),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(12)),
                        child: Row(
                          children: [
                            GestureDetector(
                              onTap: () => setState(() => _showLyrics = !_showLyrics),
                              child: Icon(_showLyrics ? Icons.image : Icons.text_fields, color: Colors.white, size: 20),
                            ),
                            const SizedBox(width: 16),
                            GestureDetector(
                              onTap: () => svc.downloadTrack(t),
                              child: const Icon(Icons.download, color: Colors.white, size: 20),
                            ),
                            const SizedBox(width: 16),
                            const Icon(Icons.queue_music, color: Colors.white54, size: 20),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ),
          );
        },
      ),
    );
  }

  String _formatDuration(Duration d) {
    final min = d.inMinutes;
    final sec = d.inSeconds.remainder(60);
    return '$min:${sec.toString().padLeft(2, '0')}';
  }
}
