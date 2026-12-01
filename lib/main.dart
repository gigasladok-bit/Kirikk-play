import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:audio_session/audio_session.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

const kBg = Color(0xFF101010);
const kCard = Color(0xFF1C1C1E);
const kAccent = Color(0xFFFFCC00);
const kOrange = Color(0xFFFF7A00);
final yt = YoutubeExplode();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: 'https://supabase.co',
    anonKey: 'sb_publishable_Yf-AIZ7tSuMLQkDPBdIpHw_kZf71mph',
  );
  await AppStore.init();
  runApp(const KirikkApp());
}

class Track {
  final String id, title, author;
  final String? path;
  String? url;
  Track({required this.id, required this.title, required this.author, this.path, this.url});
  String get thumb => 'https://youtube.com';
  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'author': author, 'path': path};
  factory Track.fromJson(Map<String, dynamic> j) =>
      Track(id: j['id'], title: j['title'] ?? '', author: j['author'] ?? '', path: j['path']);
}

class AppStore extends ChangeNotifier {
  static final AppStore i = AppStore._();
  AppStore._();

  final eq = AndroidEqualizer();
  late final player = AudioPlayer(audioPipeline: AudioPipeline(androidAudioEffects: [eq]));

  List<Track> cached = [], liked = [], recent = [], queue = [];
  List<String> history = [], artists = [];
  Set<String> busy = {};
  int idx = -1, font = 0, color = 0, sticker = 0;
  bool isDev = false, uncensored = true, shuffle = false, repeat = false, wave = false;
  String nick = 'Kirikk', mood = 'Любое', lang = 'Всё', label = 'Поиск';
  static const stickers = ['👑', '⚡', '🔥', '💎', '👾', '🎧'];

  Track? get cur => (idx >= 0 && idx < queue.length) ? queue[idx] : null;

  static Future<void> init() async {
    final s = await AudioSession.instance;
    await s.configure(const AudioSessionConfiguration.music());
    final p = await SharedPreferences.getInstance();
    i.isDev = p.getBool('dev') ?? false;
    i.nick = p.getString('nick') ?? 'Kirikk';
    i.font = p.getInt('font') ?? 0;
    i.color = p.getInt('color') ?? 0;
    i.sticker = p.getInt('sticker') ?? 0;
    i.uncensored = p.getBool('unc') ?? true;
    i.mood = p.getString('mood') ?? 'Любое';
    i.lang = p.getString('lang') ?? 'Всё';
    i.history = p.getStringList('hist') ?? [];
    i.artists = p.getStringList('art') ?? [];
    i.cached = _dec(p.getString('cached')).where((t) => t.path != null && File(t.path!).existsSync()).toList();
    i.liked = _dec(p.getString('liked'));
    i.recent = _dec(p.getString('recent'));

    i.player.playerStateStream.listen((st) {
      if (st.processingState == ProcessingState.completed) {
        if (i.repeat) {
          i.player.seek(Duration.zero);
          i.player.play();
        } else {
          i.next();
        }
      }
      i.notifyListeners();
    });
    i.player.positionStream.listen((_) => i.notifyListeners());
  }

  static List<Track> _dec(String? r) {
    if (r == null || r.isEmpty) return [];
    try {
      return (jsonDecode(r) as List).map((e) => Track.fromJson(Map<String, dynamic>.from(e))).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('dev', isDev);
    await p.setString('nick', nick);
    await p.setInt('font', font);
    await p.setInt('color', color);
    await p.setInt('sticker', sticker);
    await p.setBool('unc', uncensored);
    await p.setString('mood', mood);
    await p.setString('lang', lang);
    await p.setStringList('hist', history);
    await p.setStringList('art', artists);
    await p.setString('cached', jsonEncode(cached.map((e) => e.toJson()).toList()));
    await p.setString('liked', jsonEncode(liked.map((e) => e.toJson()).toList()));
    await p.setString('recent', jsonEncode(recent.map((e) => e.toJson()).toList()));
    notifyListeners();
  }

  TextStyle nickStyle([double sz = 18]) {
    final c = !isDev ? Colors.white : [kAccent, const Color(0xFF1DB954), const Color(0xFF00E5FF), Colors.redAccent][color % 4];
    final f = !isDev ? 0 : font;
    return TextStyle(
      fontSize: sz,
      color: c,
      fontWeight: FontWeight.bold,
      fontFamily: f == 1 ? 'monospace' : (f == 2 ? 'serif' : null),
      fontStyle: f == 3 ? FontStyle.italic : FontStyle.normal,
      letterSpacing: f == 4 ? 2.5 : 0,
    );
  }

  Future<List<Track>> search(String q, {int limit = 15}) async {
    final res = await yt.search.search('$q${uncensored ? " Explicit OR Original" : " Clean Radio Edit"}');
    final out = <Track>[];
    for (final v in res) {
      final low = v.title.toLowerCase();
      if (uncensored && (low.contains('clean') || low.contains('radio edit') || low.contains('censored') || low.contains('зацензурено'))) continue;
      out.add(Track(id: v.id.value, title: v.title, author: v.author.replaceAll(' - Topic', '').trim()));
      if (out.length >= limit) break;
    }
    return out;
  }

  Future<void> playList(List<Track> list, int index, {String lbl = 'Плейлист', bool isWave = false}) async {
    if (list.isEmpty) return;
    queue = List.from(list);
    idx = index.clamp(0, queue.length - 1);
    label = lbl;
    wave = isWave;
    await _playCur();
  }

  Future<void> startWave() async {
    final seeds = [...artists, ...cached.map((e) => e.author), ...recent.map((e) => e.author)];
    final q = seeds.isNotEmpty
        ? '${seeds[Random().nextInt(seeds.length)]} треки'
        : '${lang == "Русское" ? "русские" : lang == "Зарубежное" ? "foreign" : ""} ${mood == "Бодрое" ? "хиты рэп" : mood == "Спокойное" ? "чилл" : mood == "Грустное" ? "лирика" : "популярные треки"}'.trim();
    final list = await search(q, limit: 12);
    if (list.isNotEmpty) await playList(list, 0, lbl: 'Моя волна • $mood', isWave: true);
  }
// --- КОНЕЦ ЧАСТИ 1 ---  Future<void> _playCur() async {
    final t = cur;
    if (t == null) return;
    try {
      await player.stop();
      final hit = cached.where((e) => e.id == t.id).toList();
      if (hit.isNotEmpty && hit.first.path != null && File(hit.first.path!).existsSync()) {
        await player.setFilePath(hit.first.path!);
      } else {
        t.url ??= (await yt.videos.streamsClient.getManifest(t.id)).audioOnly.withHighestBitrate().url.toString();
        await player.setAudioSource(AudioSource.uri(Uri.parse(t.url!), headers: const {'User-Agent': 'Mozilla/5.0 (Linux; Android 13)'}));
      }
      recent.removeWhere((e) => e.id == t.id);
      recent.insert(0, t);
      if (recent.length > 15) recent.removeLast();
      await save();
      await player.play();
      if (wave && queue.length - idx <= 2) {
        yt.videos.get(t.id).then((v) => yt.videos.getRelatedVideos(v)).then((rel) {
          if (rel != null) {
            for (final r in rel.take(6)) {
              if (!queue.any((q) => q.id == r.id.value)) {
                queue.add(Track(id: r.id.value, title: r.title, author: r.author.replaceAll(' - Topic', '').trim()));
              }
            }
            notifyListeners();
          }
        }).catchError((_) {});
      }
    } catch (_) {}
    notifyListeners();
  }

  Future<void> toggle() async => player.playing ? await player.pause() : await player.play();
  Future<void> next() async {
    if (queue.isEmpty) return;
    idx = (shuffle && queue.length > 1) ? Random().nextInt(queue.length) : (idx + 1) % queue.length;
    await _playCur();
  }

  Future<void> prev() async {
    if (queue.isEmpty) return;
    idx = (idx - 1 + queue.length) % queue.length;
    await _playCur();
  }

  Future<void> toggleLike(Track t) async {
    final k = liked.indexWhere((e) => e.id == t.id);
    if (k >= 0) {
      liked.removeAt(k);
    } else {
      liked.insert(0, t);
      if (!artists.contains(t.author)) artists.add(t.author);
    }
    await save();
  }

  Future<void> download(Track t) async {
    if (busy.contains(t.id) || cached.any((e) => e.id == t.id)) return;
    busy.add(t.id);
    notifyListeners();
    try {
      final m = await yt.videos.streamsClient.getManifest(t.id);
      final stream = yt.videos.streamsClient.get(m.audioOnly.withHighestBitrate());
      final dir = await getApplicationDocumentsDirectory();
      final f = File('${dir.path}/kp_${t.id}.m4a');
      final sink = f.openWrite();
      await stream.pipe(sink);
      await sink.close();
      final saved = Track(id: t.id, title: t.title, author: t.author, path: f.path);
      cached.insert(0, saved);
      await save();
      final u = Supabase.instance.client.auth.currentUser;
      if (u != null) {
        await Supabase.instance.client.from('user_tracks').insert({'user_id': u.id, 'track_id': t.id, 'title': t.title, 'author': t.author});
      }
    } catch (_) {}
    busy.remove(t.id);
    notifyListeners();
  }
}

class KirikkApp extends StatelessWidget {
  const KirikkApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kirikk Play',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: kBg,
        primaryColor: kAccent,
        colorScheme: const ColorScheme.dark(primary: kAccent, secondary: kOrange, surface: kCard),
      ),
      home: const Shell(),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;
  @override
  void initState() {
    super.initState();
    AppStore.i.addListener(() => mounted ? setState(() {}) : null);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStore.i;
    final pages = [
      HomeScreen(goCache: () => setState(() => tab = 2)),
      const SearchScreen(),
      const CacheScreen(),
      const ProfileScreen(),
    ];
    return Scaffold(
      body: SafeArea(child: pages[tab]),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (s.cur != null)
            GestureDetector(
              onTap: () => showModalBottomSheet(context: context, isScrollControlled: true, backgroundColor: kBg, builder: (_) => const PlayerSheet()),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: const Color(0xFF222224), borderRadius: BorderRadius.circular(18)),
                child: Row(
                  children: [
                    ClipOval(child: CachedNetworkImage(imageUrl: s.cur!.thumb, width: 42, height: 42, fit: BoxFit.cover, errorWidget: (_, __, ___) => const Icon(Icons.music_note, color: kAccent))),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.cur!.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          Text(s.cur!.author, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kAccent, fontSize: 11)),
                        ],
                      ),
                    ),
                    IconButton(icon: Icon(s.player.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 30), onPressed: s.toggle),
                    IconButton(icon: const Icon(Icons.skip_next_rounded, size: 28), onPressed: s.next),
                  ],
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [Icons.home_rounded, Icons.search_rounded, Icons.library_music_rounded, Icons.person_rounded]
                  .asMap()
                  .entries
                  .map((e) => GestureDetector(
                        onTap: () => setState(() => tab = e.key),
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: tab == e.key ? 22 : 14, vertical: 8),
                          decoration: BoxDecoration(color: tab == e.key ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(24)),
                          child: Icon(e.value, color: tab == e.key ? Colors.black : Colors.white70),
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
// --- КОНЕЦ ЧАСТИ 2 ---
class HomeScreen extends StatefulWidget {
  final VoidCallback goCache;
  const HomeScreen({super.key, required this.goCache});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool loading = false;
  @override
  Widget build(BuildContext context) {
    final s = AppStore.i;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 300,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: RadialGradient(center: Alignment.topCenter, radius: 1.2, colors: [kOrange.withOpacity(0.45), kAccent.withOpacity(0.15), kBg]),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(children: [
                      Text('Kirikk Play', style: s.nickStyle(18)),
                      if (s.isDev) Text(' ${AppStore.stickers[s.sticker]}'),
                    ]),
                    Text(s.uncensored ? '18+ БЕЗ ЦЕНЗУРЫ' : 'CLEAN', style: const TextStyle(color: kAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                  ],
                ),
                const Spacer(),
                GestureDetector(
                  onTap: loading
                      ? null
                      : () async {
                          setState(() => loading = true);
                          await s.startWave();
                          if (mounted) setState(() => loading = false);
                        },
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: kAccent,
                        child: loading ? const CircularProgressIndicator(color: Colors.black) : const Icon(Icons.play_arrow_rounded, color: Colors.black, size: 34),
                      ),
                      const SizedBox(width: 12),
                      const Text('Моя волна', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text('Настроение: ${s.mood} • Язык: ${s.lang}', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.white12, foregroundColor: Colors.white),
                  onPressed: () => showModalBottomSheet(
                    context: context,
                    backgroundColor: kCard,
                    builder: (_) => StatefulBuilder(
                      builder: (ctx, setM) => Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Настройка Моей волны', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              children: ['Любое', 'Бодрое', 'Спокойное', 'Грустное']
                                  .map((m) => ChoiceChip(
                                        label: Text(m),
                                        selected: s.mood == m,
                                        selectedColor: kAccent,
                                        labelStyle: TextStyle(color: s.mood == m ? Colors.black : Colors.white),
                                        onSelected: (_) async {
                                          s.mood = m;
                                          await s.save();
                                          setM(() {});
                                          setState(() {});
                                        },
                                      ))
                                  .toList(),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              children: ['Всё', 'Русское', 'Зарубежное']
                                  .map((l) => ChoiceChip(
                                        label: Text(l),
                                        selected: s.lang == l,
                                        selectedColor: kAccent,
                                        labelStyle: TextStyle(color: s.lang == l ? Colors.black : Colors.white),
                                        onSelected: (_) async {
                                          s.lang = l;
                                          await s.save();
                                          setM(() {});
                                          setState(() {});
                                        },
                                      ))
                                  .toList(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.tune_rounded, size: 18),
                  label: const Text('Настроить'),
                ),
                const Spacer(),
              ],
            ),
          ),
          const Padding(padding: EdgeInsets.all(16), child: Text('Быстрый доступ', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
          SizedBox(
            height: 165,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _card('Мне нравится', '${s.liked.length} треков', Icons.favorite_rounded, () => s.playList(s.liked, 0, lbl: 'Мне нравится')),
                const SizedBox(width: 12),
                _card('Скачанное', '${s.cached.length} треков', Icons.download_rounded, widget.goCache),
                const SizedBox(width: 12),
                _card('Микс дня', 'Без цензуры', Icons.auto_awesome_rounded, s.startWave),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(String t, String sub, IconData ic, VoidCallback tap) => GestureDetector(
        onTap: tap,
        child: SizedBox(
          width: 120,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), gradient: const LinearGradient(colors: [kAccent, kOrange])),
                child: Icon(ic, size: 44, color: Colors.black87),
              ),
              const SizedBox(height: 6),
              Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              Text(sub, style: const TextStyle(color: Colors.white60, fontSize: 11)),
            ],
          ),
        ),
      );
}
// --- БЛОК А ---
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final ctrl = TextEditingController();
  List<Track> res = [];
  bool load = false;

  Future<void> go([String? p]) async {
    final q = (p ?? ctrl.text).trim();
    if (q.isEmpty) return;
    if (p != null) ctrl.text = p;
    setState(() => load = true);
    AppStore.i.history.remove(q);
    AppStore.i.history.insert(0, q);
    await AppStore.i.save();
    try {
      res = await AppStore.i.search(q);
    } catch (_) {}
    if (mounted) setState(() => load = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStore.i;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Поиск', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
              Row(children: [Text(s.nick, style: s.nickStyle(14)), if (s.isDev) Text(' ${AppStore.stickers[s.sticker]}')]),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: ctrl,
            onSubmitted: (_) => go(),
            decoration: InputDecoration(
              filled: true,
              fillColor: kCard,
              hintText: 'Треки, артисты, альбомы',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(icon: const Icon(Icons.arrow_forward_rounded, color: kAccent), onPressed: () => go()),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide.none),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('Без цензуры'),
                selected: s.uncensored,
                selectedColor: kAccent,
                labelStyle: TextStyle(color: s.uncensored ? Colors.black : Colors.white, fontWeight: FontWeight.bold),
                onSelected: (_) async {
                  s.uncensored = true;
                  await s.save();
                  setState(() {});
                },
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('С цензурой'),
                selected: !s.uncensored,
                selectedColor: kAccent,
                labelStyle: TextStyle(color: !s.uncensored ? Colors.black : Colors.white, fontWeight: FontWeight.bold),
                onSelected: (_) async {
                  s.uncensored = false;
                  await s.save();
                  setState(() {});
                },
              ),
            ],
          ),
        ),
        if (load) const LinearProgressIndicator(color: kAccent),
        Expanded(
          child: res.isNotEmpty
              ? ListView.builder(itemCount: res.length, itemBuilder: (_, i) => TrackRow(t: res[i], onTap: () => s.playList(res, i, lbl: 'Поиск')))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (s.recent.isNotEmpty) ...[
                      const Text('Недавние', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 140,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: s.recent.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 12),
                          itemBuilder: (_, i) => GestureDetector(
                            onTap: () => s.playList(s.recent, i, lbl: 'Недавние'),
                            child: SizedBox(
                              width: 100,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ClipRRect(borderRadius: BorderRadius.circular(14), child: CachedNetworkImage(imageUrl: s.recent[i].thumb, width: 100, height: 100, fit: BoxFit.cover)),
                                  const SizedBox(height: 4),
                                  Text(s.recent[i].title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                    ...s.history.map((h) => ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.history), title: Text(h), onTap: () => go(h))),
                  ],
                ),
        ),
      ],
    );
  }
}

class TrackRow extends StatelessWidget {
  final Track t;
  final VoidCallback onTap;
  final bool del;
  const TrackRow({super.key, required this.t, required this.onTap, this.del = false});

  @override
  Widget build(BuildContext context) {
    final s = AppStore.i;
    final ok = s.cached.any((e) => e.id == t.id);
    return ListTile(
      onTap: onTap,
      leading: ClipRRect(borderRadius: BorderRadius.circular(10), child: CachedNetworkImage(imageUrl: t.thumb, width: 48, height: 48, fit: BoxFit.cover, errorWidget: (_, __, ___) => const Icon(Icons.music_note, color: kAccent))),
      title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: GestureDetector(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ArtistPage(name: t.author))),
        child: Text(t.author, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kAccent, fontSize: 12)),
      ),
      trailing: del
          ? IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              onPressed: () async {
                if (t.path != null && File(t.path!).existsSync()) await File(t.path!).delete();
                s.cached.removeWhere((e) => e.id == t.id);
                await s.save();
              },
            )
          : s.busy.contains(t.id)
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: kAccent, strokeWidth: 2))
              : IconButton(icon: Icon(ok ? Icons.check_circle_rounded : Icons.download_rounded, color: ok ? kAccent : Colors.white70), onPressed: () => s.download(t)),
    );
  }
}

class ArtistPage extends StatelessWidget {
  final String name;
  const ArtistPage({super.key, required this.name});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: FutureBuilder<List<Track>>(
        future: AppStore.i.search(name, limit: 20),
        builder: (_, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: kAccent));
          final list = snap.data!;
          return ListView(
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kOrange.withOpacity(0.5), kBg])),
                child: Column(
                  children: [
                    CircleAvatar(radius: 50, backgroundImage: list.isNotEmpty ? NetworkImage(list.first.thumb) : null),
                    const SizedBox(height: 12),
                    Text(name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: kAccent, foregroundColor: Colors.black),
                      onPressed: () => AppStore.i.playList(list, 0, lbl: name),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('Слушать популярное', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
              ...list.asMap().entries.map((e) => TrackRow(t: e.value, onTap: () => AppStore.i.playList(list, e.key, lbl: name))),
            ],
          );
        },
      ),
    );
  }
}

class CacheScreen extends StatelessWidget {
  const CacheScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = AppStore.i;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(padding: const EdgeInsets.all(16), child: Text('Скачанное (Офлайн: ${s.cached.length})', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900))),
        Expanded(
          child: s.cached.isEmpty
              ? const Center(child: Text('В кэше пока пусто', style: TextStyle(color: Colors.white60)))
              : ListView.builder(itemCount: s.cached.length, itemBuilder: (_, i) => TrackRow(t: s.cached[i], del: true, onTap: () => s.playList(s.cached, i, lbl: 'Скачанное'))),
        ),
      ],
    );
  }
}
// --- БЛОК Б ---
class PlayerSheet extends StatefulWidget {
  const PlayerSheet({super.key});
  @override
  State<PlayerSheet> createState() => _PlayerSheetState();
}

class _PlayerSheetState extends State<PlayerSheet> {
  bool lyricsMode = false;
  String lyrics = '';
  String? lastId;

  Future<void> loadLyrics(Track t) async {
    lastId = t.id;
    setState(() => lyrics = 'Ищу текст...');
    try {
      final clean = t.title.replaceAll(RegExp(r'\(.*?\)|\[.*?\]'), '').trim();
      final r = await http.get(Uri.parse('https://lyrics.ovh{Uri.encodeComponent(t.author)}/${Uri.encodeComponent(clean)}')).timeout(const Duration(seconds: 5));
      if (mounted) setState(() => lyrics = r.statusCode == 200 ? (jsonDecode(r.body)['lyrics'] ?? 'Текст не найден') : 'Текст недоступен');
    } catch (_) {
      if (mounted) setState(() => lyrics = 'Не удалось загрузить текст');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStore.i;
    final t = s.cur;
    if (t == null) return const SizedBox.shrink();
    if (lyricsMode && lastId != t.id) loadLyrics(t);

    final pos = s.player.position;
    final dur = s.player.duration ?? const Duration(seconds: 1);
    final maxMs = dur.inMilliseconds > 0 ? dur.inMilliseconds.toDouble() : 1.0;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32), onPressed: () => Navigator.pop(context)),
                Text(s.label, style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(width: 48),
              ],
            ),
            const Spacer(),
            if (!lyricsMode)
              ClipRRect(borderRadius: BorderRadius.circular(20), child: CachedNetworkImage(imageUrl: t.thumb, width: 290, height: 290, fit: BoxFit.cover))
            else
              Container(
                height: 290,
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(20)),
                child: SingleChildScrollView(child: Text(lyrics, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
              ),
            const Spacer(),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                      GestureDetector(
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(context, MaterialPageRoute(builder: (_) => ArtistPage(name: t.author)));
                        },
                        child: Text(t.author, style: const TextStyle(color: kAccent, fontSize: 14)),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(s.liked.any((e) => e.id == t.id) ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: kAccent, size: 28),
                  onPressed: () => s.toggleLike(t),
                ),
              ],
            ),
            Slider(
              value: pos.inMilliseconds.clamp(0, dur.inMilliseconds).toDouble(),
              max: maxMs,
              activeColor: kAccent,
              onChanged: (v) => s.player.seek(Duration(milliseconds: v.toInt())),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(icon: Icon(Icons.shuffle_rounded, color: s.shuffle ? kAccent : Colors.white60), onPressed: () => setState(() => s.shuffle = !s.shuffle)),
                IconButton(icon: const Icon(Icons.skip_previous_rounded, size: 40), onPressed: s.prev),
                CircleAvatar(
                  radius: 34,
                  backgroundColor: kAccent,
                  child: IconButton(icon: Icon(s.player.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.black, size: 38), onPressed: s.toggle),
                ),
                IconButton(icon: const Icon(Icons.skip_next_rounded, size: 40), onPressed: s.next),
                IconButton(icon: Icon(Icons.repeat_one_rounded, color: s.repeat ? kAccent : Colors.white60), onPressed: () => setState(() => s.repeat = !s.repeat)),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.equalizer_rounded, color: kAccent),
                  onPressed: () => showModalBottomSheet(
                    context: context,
                    backgroundColor: kCard,
                    builder: (_) => FutureBuilder<AndroidEqualizerParameters>(
                      future: s.eq.parameters,
                      builder: (_, snap) {
                        if (!snap.hasData) return const SizedBox(height: 200, child: Center(child: CircularProgressIndicator(color: kAccent)));
                        final p = snap.data!;
                        return StatefulBuilder(
                          builder: (_, setE) => Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text('Эквалайзер', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                                    StreamBuilder<bool>(
                                      stream: s.eq.enabledStream,
                                      builder: (_, b) => Switch(value: b.data ?? false, activeColor: kAccent, onChanged: (v) async => await s.eq.setEnabled(v)),
                                    ),
                                  ],
                                ),
                                ...p.bands.map((band) => StreamBuilder<double>(
                                      stream: band.gainStream,
                                      builder: (_, g) => Slider(
                                        min: p.minDecibels,
                                        max: p.maxDecibels,
                                        value: (g.data ?? band.gain).clamp(p.minDecibels, p.maxDecibels),
                                        activeColor: kAccent,
                                        onChanged: band.setGain,
                                      ),
                                    )),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                Row(
                  children: [
                    IconButton(
                      icon: Icon(Icons.lyrics_rounded, color: lyricsMode ? kAccent : Colors.white),
                      onPressed: () {
                        setState(() => lyricsMode = !lyricsMode);
                        if (lyricsMode) loadLyrics(t);
                      },
                    ),
                    IconButton(icon: const Icon(Icons.download_rounded, color: kAccent), onPressed: () => s.download(t)),
                  ],
                ),
              ],
            ),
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
  final emailC = TextEditingController(), passC = TextEditingController(), impC = TextEditingController(), nickC = TextEditingController(text: AppStore.i.nick);
  int taps = 0;
  String status = '';

  @override
  Widget build(BuildContext context) {
    final s = AppStore.i;
    final u = Supabase.instance.client.auth.currentUser;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () async {
              taps++;
              if (taps >= 5 && !s.isDev) {
                s.isDev = true;
                await s.save();
                setState(() {});
              }
            },
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(18), border: s.isDev ? Border.all(color: kAccent) : null),
              child: Row(
                children: [
                  CircleAvatar(radius: 26, backgroundColor: kAccent, child: Text(s.isDev ? AppStore.stickers[s.sticker] : 'K', style: const TextStyle(fontSize: 22, color: Colors.black))),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Text(s.nick, style: s.nickStyle(20)),
                        if (s.isDev) const Text('  [DEV ⚡]', style: TextStyle(color: kAccent, fontWeight: FontWeight.bold, fontSize: 12)),
                      ]),
