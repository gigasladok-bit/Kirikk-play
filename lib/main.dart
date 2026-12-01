import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audio_session/audio_session.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

const Color kBg = Color(0xFF121212);
const Color kCard = Color(0xFF181818);
const Color kCard2 = Color(0xFF1E1E1E);
const Color kAccent = Color(0xFF1DB954);

const String kSupabaseUrl = 'https://ysiwwrzopslwjfkxfwif.supabase.co';
const String kSupabaseKey = 'sb_publishable_Yf-AIZ7tSuMLQkDPBdIpHw_kZf71mph';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: kSupabaseUrl, anonKey: kSupabaseKey);
  await PlayerService.instance.init();
  runApp(const MusicApp());
}

class MusicApp extends StatelessWidget {
  const MusicApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Music',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: kBg,
        primaryColor: kAccent,
        colorScheme: const ColorScheme.dark(
          primary: kAccent,
          secondary: kAccent,
          surface: kCard,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: kBg,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: kCard2,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: kAccent,
            foregroundColor: Colors.black,
            minimumSize: const Size.fromHeight(48),
          ),
        ),
        bottomNavigationBarTheme: const BottomNavigationBarThemeData(
          backgroundColor: kCard,
          selectedItemColor: kAccent,
          unselectedItemColor: Colors.white70,
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

class Track {
  final String id;
  final String title;
  final String author;
  String? streamUrl;
  final String? localPath;

  Track({
    required this.id,
    required this.title,
    required this.author,
    this.streamUrl,
    this.localPath,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'author': author,
        'localPath': localPath,
      };

  factory Track.fromJson(Map<String, dynamic> j) => Track(
        id: j['id'] as String,
        title: (j['title'] as String?) ?? '',
        author: (j['author'] as String?) ?? '',
        localPath: j['localPath'] as String?,
      );
}

class CacheService {
  static const String _key = 'cached_tracks';

  static Future<List<Track>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return <Track>[];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => Track.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return <Track>[];
    }
  }

  static Future<void> saveAll(List<Track> tracks) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode(tracks.map((t) => t.toJson()).toList()),
    );
  }

  static Future<Directory> _cacheDir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/music_cache');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static Future<Track> download(
    Track track,
    String url,
    void Function(double progress) onProgress,
  ) async {
    final dir = await _cacheDir();
    final file = File('${dir.path}/${track.id}.m4a');
    final client = http.Client();
    IOSink? sink;
    try {
      final req = http.Request('GET', Uri.parse(url));
      final resp = await client.send(req);
      final total = resp.contentLength ?? 0;
      var received = 0;
      sink = file.openWrite();
      await for (final chunk in resp.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) {
          onProgress((received / total).clamp(0.0, 1.0));
        }
      }
      await sink.flush();
      await sink.close();
      sink = null;
      return Track(
        id: track.id,
        title: track.title,
        author: track.author,
        localPath: file.path,
      );
    } catch (e) {
      try {
        await sink?.close();
      } catch (_) {}
      if (await file.exists()) {
        try {
          await file.delete();
        } catch (_) {}
      }
      rethrow;
    } finally {
      client.close();
    }
  }
}

class SupaService {
  static SupabaseClient get client => Supabase.instance.client;

  static User? get user => client.auth.currentUser;

  static Future<void> saveTrack(Track t) async {
    final u = user;
    if (u == null) return;
    try {
      await client
          .from('user_tracks')
          .delete()
          .eq('user_id', u.id)
          .eq('track_id', t.id);
      await client.from('user_tracks').insert({
        'user_id': u.id,
        'track_id': t.id,
        'title': t.title,
        'author': t.author,
      });
    } catch (_) {}
  }

  static Future<List<Track>> loadTracks() async {
    final u = user;
    if (u == null) return <Track>[];
    final data =
        await client.from('user_tracks').select().eq('user_id', u.id);
    final list = data as List<dynamic>;
    return list.map((e) {
      final m = Map<String, dynamic>.from(e as Map);
      return Track(
        id: (m['track_id'] as String?) ?? '',
        title: (m['title'] as String?) ?? '',
        author: (m['author'] as String?) ?? '',
      );
    }).toList();
  }
}

class PlayerService extends ChangeNotifier {
  PlayerService._();
  static final PlayerService instance = PlayerService._();

  final AudioPlayer _player = AudioPlayer();
  List<Track> _queue = <Track>[];
  int _currentIndex = -1;
  bool _busy = false;

  AudioPlayer get player => _player;
  List<Track> get queue => _queue;

  Track? get current {
    if (_currentIndex < 0 || _currentIndex >= _queue.length) return null;
    return _queue[_currentIndex];
  }

  Future<void> init() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());

    _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        next();
      }
      notifyListeners();
    });
    _player.positionStream.listen((_) => notifyListeners());
    _player.durationStream.listen((_) => notifyListeners());
  }

  Future<void> playQueue(List<Track> tracks, int index) async {
    if (tracks.isEmpty || index < 0 || index >= tracks.length) return;
    _queue = List<Track>.from(tracks);
    _currentIndex = index;
    await _playCurrent();
    notifyListeners();
  }

  Future<void> _playCurrent() async {
    if (_busy) return;
    final t = current;
    if (t == null) return;
    _busy = true;
    try {
      await _player.stop();
      if (t.localPath != null && File(t.localPath!).existsSync()) {
        await _player.setFilePath(t.localPath!);
      } else {
        if (t.streamUrl == null || t.streamUrl!.isEmpty) {
          final yt = YoutubeExplode();
          try {
            final manifest =
                await yt.videos.streamsClient.getManifest(t.id);
            final audio = manifest.audioOnly.withHighestBitrate();
            t.streamUrl = audio.url.toString();
          } finally {
            yt.close();
          }
        }
        await _player.setUrl(t.streamUrl!);
      }
      await _player.play();
    } catch (e) {
      debugPrint('PLAY ERROR: $e');
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> toggle() async {
    if (_player.playing) {
      await _player.pause();
    } else {
      if (_player.processingState == ProcessingState.idle ||
          _player.duration == null) {
        if (current != null) {
          await _playCurrent();
        }
      } else {
        await _player.play();
      }
    }
    notifyListeners();
  }

  Future<void> next() async {
    if (_queue.isEmpty) return;
    _currentIndex = (_currentIndex + 1) % _queue.length;
    await _playCurrent();
  }

  Future<void> prev() async {
    if (_queue.isEmpty) return;
    _currentIndex = (_currentIndex - 1 + _queue.length) % _queue.length;
    await _playCurrent();
  }

  Future<void> seek(Duration d) async {
    try {
      await _player.seek(d);
    } catch (_) {}
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: const [
          SearchScreen(),
          CacheScreen(),
          ImportScreen(),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MiniPlayer(),
          BottomNavigationBar(
            type: BottomNavigationBarType.fixed,
            currentIndex: _index,
            onTap: (i) => setState(() => _index = i),
            items: const [
              BottomNavigationBarItem(
                  icon: Icon(Icons.search), label: 'Поиск'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.download_done), label: 'Кэш'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.person), label: 'Импорт'),
            ],
          ),
        ],
      ),
    );
  }
}

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final svc = PlayerService.instance;
    return AnimatedBuilder(
      animation: svc,
      builder: (_, __) {
        final t = svc.current;
        if (t == null) return const SizedBox.shrink();
        final pos = svc.player.position;
        final dur = svc.player.duration ?? Duration.zero;
        final maxMs = dur.inMilliseconds > 0 ? dur.inMilliseconds : 1;
        final curMs = pos.inMilliseconds.clamp(0, maxMs).toDouble();
        return Container(
          color: kCard,
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                        Text(
                          t.author,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.skip_previous),
                    onPressed: svc.prev,
                  ),
                  IconButton(
                    icon: Icon(
                        svc.player.playing ? Icons.pause : Icons.play_arrow),
                    color: kAccent,
                    onPressed: svc.toggle,
                  ),
                  IconButton(
                    icon: const Icon(Icons.skip_next),
                    onPressed: svc.next,
                  ),
                ],
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 2,
                  thumbShape:
                      const RoundSliderThumbShape(enabledThumbRadius: 5),
                  overlayShape:
                      const RoundSliderOverlayShape(overlayRadius: 12),
                  activeTrackColor: kAccent,
                  inactiveTrackColor: Colors.white24,
                  thumbColor: kAccent,
                ),
                child: Slider(
                  value: curMs,
                  max: maxMs.toDouble(),
                  onChanged: (v) =>
                      svc.seek(Duration(milliseconds: v.toInt())),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _ctrl = TextEditingController();
  bool _uncensored = true;
  bool _loading = false;
  List<Track> _results = <Track>[];
  final Set<String> _downloading = <String>{};
  final Map<String, double> _progress = <String, double>{};

  static const List<String> _badMarkers = [
    'clean',
    'radio edit',
    'censored',
    'зацензурено жёстко',
  ];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _search() async {
    final q = _ctrl.text.trim();
    if (q.isEmpty) return;
    setState(() {
      _loading = true;
      _results = <Track>[];
    });
    final yt = YoutubeExplode();
    try {
      final query = _uncensored ? '$q Explicit Original' : q;
      final raw = await yt.search.search(query);
      final filtered = <Track>[];
      for (final v in raw) {
        final title = v.title;
        if (_uncensored) {
          final lower = title.toLowerCase();
          bool bad = false;
          for (final m in _badMarkers) {
            if (lower.contains(m)) {
              bad = true;
              break;
            }
          }
          if (bad) continue;
        }
        filtered.add(Track(
          id: v.id.value,
          title: title,
          author: v.author,
        ));
        if (filtered.length >= 30) break;
      }
      if (!mounted) return;
      setState(() => _results = filtered);
    } catch (e) {
      _snack('Ошибка поиска: $e');
    } finally {
      yt.close();
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _download(Track t) async {
    if (_downloading.contains(t.id)) return;
    setState(() {
      _downloading.add(t.id);
      _progress[t.id] = 0.0;
    });
    final yt = YoutubeExplode();
    try {
      final manifest = await yt.videos.streamsClient.getManifest(t.id);
      final audio = manifest.audioOnly.withHighestBitrate();
      final url = audio.url.toString();
      final cached = await CacheService.download(t, url, (p) {
        if (mounted) setState(() => _progress[t.id] = p);
      });
      final list = await CacheService.loadAll();
      list.removeWhere((x) => x.id == cached.id);
      list.add(cached);
      await CacheService.saveAll(list);
      await SupaService.saveTrack(t);
      _snack('Скачано: ${t.title}');
    } catch (e) {
      _snack('Ошибка загрузки: $e');
    } finally {
      yt.close();
      if (mounted) {
        setState(() {
          _downloading.remove(t.id);
          _progress.remove(t.id);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _search(),
                    decoration: const InputDecoration(
                      hintText: 'Поиск песен',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.search, color: kAccent),
                  onPressed: _search,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _uncensored
                        ? 'Все песни без цензуры (Оригинал)'
                        : 'Версия с цензурой',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
                Switch(
                  value: _uncensored,
                  activeColor: kAccent,
                  onChanged: (v) => setState(() => _uncensored = v),
                ),
              ],
            ),
          ),
          if (_loading) const LinearProgressIndicator(color: kAccent),
          Expanded(
            child: _results.isEmpty
                ? const Center(
                    child: Text(
                      'Введите запрос и нажмите поиск',
                      style: TextStyle(color: Colors.white54),
                    ),
                  )
                : ListView.builder(
                    itemCount: _results.length,
                    itemBuilder: (_, i) {
                      final t = _results[i];
                      final isDl = _downloading.contains(t.id);
                      return ListTile(
                        leading: IconButton(
                          icon: const Icon(Icons.play_circle_fill,
                              color: kAccent),
                          onPressed: () => PlayerService.instance
                              .playQueue(_results, i),
                        ),
                        title: Text(t.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis),
                        subtitle: Text(t.author,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                        trailing: isDl
                            ? SizedBox(
                                width: 42,
                                height: 42,
                                child: Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: CircularProgressIndicator(
                                    value: _progress[t.id] ?? 0,
                                    strokeWidth: 3,
                                    color: kAccent,
                                  ),
                                ),
                              )
                            : IconButton(
                                icon: const Icon(Icons.download,
                                    color: kAccent),
                                onPressed: () => _download(t),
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

class CacheScreen extends StatefulWidget {
  const CacheScreen({super.key});
  @override
  State<CacheScreen> createState() => _CacheScreenState();
}

class _CacheScreenState extends State<CacheScreen> {
  List<Track> _tracks = <Track>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await CacheService.loadAll();
    if (!mounted) return;
    setState(() => _tracks = list);
  }

  Future<void> _deleteAt(int i) async {
    final t = _tracks[i];
    if (t.localPath != null) {
      final f = File(t.localPath!);
      if (await f.exists()) {
        try {
          await f.delete();
        } catch (_) {}
      }
    }
    _tracks.removeAt(i);
    await CacheService.saveAll(_tracks);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _load,
        color: kAccent,
        child: _tracks.isEmpty
            ? ListView(
                children: const [
                  SizedBox(height: 120),
                  Center(
                    child: Text(
                      'Кэш пуст. Скачайте треки во вкладке «Поиск».',
                      style: TextStyle(color: Colors.white54),
                    ),
                  ),
                ],
              )
            : ListView.builder(
                itemCount: _tracks.length,
                itemBuilder: (_, i) {
                  final t = _tracks[i];
                  return ListTile(
                    leading: IconButton(
                      icon: const Icon(Icons.play_circle_fill,
                          color: kAccent),
                      onPressed: () => PlayerService.instance
                          .playQueue(_tracks, i),
                    ),
                    title: Text(t.title,
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                    subtitle: Text(t.author,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _deleteAt(i),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

List<String> _parseCsvLine(String line) {
  final result = <String>[];
  var cur = '';
  var inQuotes = false;
  for (var i = 0; i < line.length; i++) {
    final c = line[i];
    if (c == '"') {
      if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
        cur += '"';
        i++;
      } else {
        inQuotes = !inQuotes;
      }
    } else if (c == ',' && !inQuotes) {
      result.add(cur.trim());
      cur = '';
    } else {
      cur += c;
    }
  }
  result.add(cur.trim());
  return result;
}

List<Track> parseImportLines(String text) {
  final result = <Track>[];
  final lines = text.split(RegExp(r'\r?\n'));
  for (var raw in lines) {
    var line = raw.trim();
    if (line.isEmpty) continue;
    final lower = line.toLowerCase();
    if (lower.startsWith('track name') || lower.startsWith('название')) {
      continue;
    }

    String title = '';
    String author = '';

    if (line.contains(',')) {
      final parts = _parseCsvLine(line);
      if (parts.length >= 2) {
        title = parts[0];
        author = parts[1];
      } else if (parts.isNotEmpty) {
        title = parts[0];
      }
    } else if (line.contains(' – ')) {
      final parts = line.split(' – ');
      author = parts[0];
      title = parts.sublist(1).join(' – ');
    } else if (line.contains(' - ')) {
      final parts = line.split(' - ');
      author = parts[0];
      title = parts.sublist(1).join(' - ');
    } else {
      title = line;
    }

    title = title.replaceAll('"', '').trim();
    author = author.replaceAll('"', '').trim();

    if (title.isEmpty && author.isEmpty) continue;
    result.add(Track(id: '', title: title, author: author));
  }
  return result;
}

class ImportScreen extends StatefulWidget {
  const ImportScreen({super.key});
  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends State<ImportScreen> {
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();
  final TextEditingController _importCtrl = TextEditingController();

  bool _authBusy = false;
  bool _importing = false;
  int _importDone = 0;
  int _importTotal = 0;
  String _importCurrent = '';

  User? _user;
  bool _guest = false;
  StreamSubscription<AuthState>? _authSub;

  @override
  void initState() {
    super.initState();
    _user = Supabase.instance.client.auth.currentUser;
    _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (!mounted) return;
      setState(() => _user = data.session?.user);
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _importCtrl.dispose();
    super.dispose();
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _signIn() async {
    setState(() => _authBusy = true);
    try {
      await Supabase.instance.client.auth.signInWithPassword(
        email: _emailCtrl.text.trim(),
        password: _passCtrl.text,
      );
      _snack('Вход выполнен');
    } catch (e) {
      _snack('Ошибка входа: $e');
    } finally {
      if (mounted) setState(() => _authBusy = false);
    }
  }

  Future<void> _signUp() async {
    setState(() => _authBusy = true);
    try {
      await Supabase.instance.client.auth.signUp(
        email: _emailCtrl.text.trim(),
        password: _passCtrl.text,
      );
      _snack('Регистрация. Проверьте почту для подтверждения.');
    } catch (e) {
      _snack('Ошибка регистрации: $e');
    } finally {
      if (mounted) setState(() => _authBusy = false);
    }
  }

  Future<void> _signOut() async {
    await Supabase.instance.client.auth.signOut();
  }

  Future<void> _restoreCloud() async {
    try {
      final list = await SupaService.loadTracks();
      if (!mounted) return;
      if (list.isEmpty) {
        _snack('В облаке нет сохранённых треков');
        return;
      }
      final text =
          list.map((t) => '${t.author} - ${t.title}').join('\n');
      _importCtrl.text = text;
      setState(() {});
      _snack('Загружено ${list.length} треков из облака');
    } catch (e) {
      _snack('Ошибка восстановления: $e');
    }
  }

  Future<void> _openTuneMyMusic() async {
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const TuneMyMusicScreen()),
    );
    if (result != null && result.trim().isNotEmpty) {
      _importCtrl.text = result;
      setState(() {});
      _promptImport();
    }
  }

  Future<void> _pickFile() async {
    try {
      final r = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['txt', 'csv'],
      );
      if (r == null || r.files.isEmpty) return;
      final f = r.files.first;
      if (f.path == null) return;
      final content = await File(f.path!).readAsString();
      _importCtrl.text = content;
      setState(() {});
      _snack('Файл загружен');
    } catch (e) {
      _snack('Ошибка чтения файла: $e');
    }
  }

  void _promptImport() {
    final tracks = parseImportLines(_importCtrl.text);
    if (tracks.isEmpty) {
      _snack('Список треков пуст');
      return;
    }
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kCard2,
        title: const Text('Начать импорт?'),
        content: Text(
            'Найдено ${tracks.length} треков. Начать поиск и скачивание?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _runImport(tracks);
            },
            child: const Text('Начать',
                style: TextStyle(color: kAccent)),
          ),
        ],
      ),
    );
  }

  Future<void> _runImport(List<Track> tracks) async {
    setState(() {
      _importing = true;
      _importDone = 0;
      _importTotal = tracks.length;
      _importCurrent = '';
    });
    final yt = YoutubeExplode();
    try {
      for (var i = 0; i < tracks.length; i++) {
        if (!mounted) return;
        final wanted = tracks[i];
        setState(() {
          _importCurrent = '${wanted.author} - ${wanted.title}';
        });
        try {
          final query =
              '${wanted.author} ${wanted.title} Explicit Original'.trim();
          final results = await yt.search.search(query);
          if (results.isEmpty) {
            if (mounted) setState(() => _importDone = i + 1);
            continue;
          }
          final v = results.first;
          final lower = v.title.toLowerCase();
          if (lower.contains('clean') || lower.contains('censored')) {
            if (mounted) setState(() => _importDone = i + 1);
            continue;
          }
          final track = Track(
            id: v.id.value,
            title: v.title,
            author: v.author,
          );
          final manifest =
              await yt.videos.streamsClient.getManifest(track.id);
          final audio = manifest.audioOnly.withHighestBitrate();
          final url = audio.url.toString();
          final cached =
              await CacheService.download(track, url, (_) {});
          final list = await CacheService.loadAll();
          list.removeWhere((x) => x.id == cached.id);
          list.add(cached);
          await CacheService.saveAll(list);
          await SupaService.saveTrack(track);
        } catch (_) {}
        if (mounted) setState(() => _importDone = i + 1);
      }
    } finally {
      yt.close();
      if (mounted) setState(() => _importing = false);
    }
  }

  Widget _buildAccountCard() {
    if (_guest) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Гостевой режим',
              style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          const Text(
              'Синхронизация с облаком недоступна, кэш работает локально.',
              style: TextStyle(color: Colors.white70, fontSize: 12)),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => setState(() => _guest = false),
            child: const Text('Войти'),
          ),
        ],
      );
    }

    if (_user == null) {
      return Column(
        children: [
          TextField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _passCtrl,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Пароль'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: _authBusy ? null : _signIn,
                  child: const Text('Войти'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: _authBusy ? null : _signUp,
                  child: const Text('Регистрация'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => setState(() => _guest = true),
            child: const Text('Продолжить без аккаунта'),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Вы вошли как ${_user!.email ?? ''}',
            style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        ElevatedButton(
          onPressed: _restoreCloud,
          child: const Text('Восстановить треки из облака'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _signOut,
          child: const Text('Выйти'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: kCard2,
              borderRadius: BorderRadius.circular(12),
            ),
            child: _buildAccountCard(),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            icon: const Icon(Icons.music_note),
            label: const Text('Перенести через TuneMyMusic (встроенный)'),
            onPressed: _openTuneMyMusic,
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.file_open),
            label: const Text('Загрузить файл .txt / .csv с телефона'),
            onPressed: _pickFile,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _importCtrl,
            maxLines: 8,
            decoration: const InputDecoration(
              hintText: 'Исполнитель - Название\n...',
            ),
          ),
          const SizedBox(height: 8),
          ElevatedButton(
            onPressed: _importing ? null : _promptImport,
            child: const Text('Начать импорт'),
          ),
          if (_importing) ...[
            const SizedBox(height: 14),
            Text('Скачано $_importDone из $_importTotal'),
            const SizedBox(height: 4),
            Text(_importCurrent,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 12, color: Colors.white70)),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: _importTotal > 0 ? _importDone / _importTotal : 0,
              color: kAccent,
              backgroundColor: Colors.white12,
            ),
          ],
        ],
      ),
    );
  }
}

class TuneMyMusicScreen extends StatefulWidget {
  const TuneMyMusicScreen({super.key});
  @override
  State<TuneMyMusicScreen> createState() => _TuneMyMusicScreenState();
}

class _TuneMyMusicScreenState extends State<TuneMyMusicScreen> {
  late final WebViewController _controller;

  static const String _js =
      '''
(function() {
  if (window.__mmBridgeInstalled) return;
  window.__mmBridgeInstalled = true;
  try {
    var origCreate = URL.createObjectURL;
    URL.createObjectURL = function(blob) {
      var url = origCreate.call(URL, blob);
      try {
        var reader = new FileReader();
        reader.onload = function() {
          try { FlutterBridge.postMessage(String(reader.result)); } catch(e) {}
        };
        reader.readAsText(blob);
      } catch(e) {}
      return url;
    };
  } catch(e) {}
  try {
    var origClick = HTMLAnchorElement.prototype.click;
    HTMLAnchorElement.prototype.click = function() {
      try {
        var href = this.href || '';
        if (href.indexOf('data:') === 0) {
          var idx = href.indexOf(',');
          if (idx > 0) {
            var decoded = decodeURIComponent(href.substring(idx + 1));
            FlutterBridge.postMessage(decoded);
          }
        }
      } catch(e) {}
      return origClick.call(this);
    };
  } catch(e) {}
})();
''';

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'FlutterBridge',
        onMessageReceived: (msg) => _handleText(msg.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            _controller.runJavaScript(_js);
          },
          onNavigationRequest: (req) {
            final url = req.url.toLowerCase();
            if (url.endsWith('.txt') || url.endsWith('.csv')) {
              _fetchAndReturn(req.url);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(
          Uri.parse('https://www.tunemymusic.com/ru/transfer'));
  }

  Future<void> _fetchAndReturn(String url) async {
    try {
      final resp = await http.get(Uri.parse(url));
      if (resp.statusCode == 200 && resp.body.isNotEmpty) {
        _handleText(resp.body);
      }
    } catch (_) {}
  }

  void _handleText(String text) {
    final t = text.trim();
    if (t.isEmpty) return;
    if (!mounted) return;
    Navigator.of(context).pop(t);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('TuneMyMusic')),
      body: WebViewWidget(controller: _controller),
    );
  }
}
