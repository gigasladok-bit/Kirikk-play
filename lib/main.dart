// === НАЧАЛО ШАГА 5 (MAIN.DART ЧАСТЬ 1) ===
import 'screens.dart';
import 'services.dart';
import 'dart:async';
import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Supabase.initialize(url: kSupabaseUrl, anonKey: kSupabaseKey);
  } catch (e) {
    debugPrint('SUPA INIT: $e');
  }
  await PrefsService.load();
  await AudioService.instance.init();
  runApp(const KirikkPlayApp());
}

class KirikkPlayApp extends StatelessWidget {
  const KirikkPlayApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'K-Sound',
      scaffoldMessengerKey: rootMessengerKey,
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
      home: const SplashScreen(),
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _fade;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _scale = Tween<double>(begin: 0.72, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack),
    );
    _ctrl.forward();

    Timer(const Duration(milliseconds: 2200), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 550),
          pageBuilder: (_, __, ___) => const MainShell(),
          transitionsBuilder: (_, anim, __, child) =>
              FadeTransition(opacity: anim, child: child),
        ),
      );
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.center,
            radius: 0.85,
            colors: [
              kAccentOrange.withValues(alpha: 0.25),
              kAccent.withValues(alpha: 0.08),
              kBg,
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),
              FadeTransition(
                opacity: _fade,
                child: ScaleTransition(
                  scale: _scale,
                  child: Column(
                    children: [
                      Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            colors: [kAccent, kAccentOrange],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: kAccent.withValues(alpha: 0.5),
                              blurRadius: 32,
                              spreadRadius: 4,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.graphic_eq_rounded,
                          size: 54,
                          color: Colors.black,
                        ),
                      ),
                      const SizedBox(height: 28),
                      const Text(
                        'DEVELOPER',
                        style: TextStyle(
                          color: kAccent,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 6,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'KIRIKK',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 38,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 4,
                          shadows: [
                            Shadow(
                              color: kAccent.withValues(alpha: 0.85),
                              blurRadius: 24,
                            ),
                            Shadow(
                              color: kAccentOrange.withValues(alpha: 0.65),
                              blurRadius: 38,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 64, vertical: 36),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: const LinearProgressIndicator(
                    minHeight: 3,
                    backgroundColor: kCard,
                    valueColor: AlwaysStoppedAnimation<Color>(kAccent),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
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
      HomeScreen(
        onOpenCache: () => setState(() => _tab = 2),
        onOpenProfile: () => setState(() => _tab = 3),
      ),
      const SearchScreen(),
      const CacheScreen(),
      const ProfileScreen(),
    ];
    return Scaffold(
      body: SafeArea(child: pages[_tab]),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: kBg,
          border: Border(
            top: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
          ),
        ),
        child: Column(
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
                  margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        kNavBg,
                        kCard.withValues(alpha: 0.95),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: kAccent.withValues(alpha: 0.25),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.45),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: CachedNetworkImage(
                          imageUrl: a.current!.thumbnail,
                          width: 44,
                          height: 44,
                          fit: BoxFit.cover,
                          placeholder: (_, __) => Container(
                            width: 44,
                            height: 44,
                            color: kCard,
                            child: const Icon(Icons.music_note, color: kAccent, size: 20),
                          ),
                          errorWidget: (_, __, ___) => Container(
                            width: 44,
                            height: 44,
                            color: kCard,
                            child: const Icon(Icons.music_note, color: kAccent, size: 20),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              a.current!.title,
// === ХВОСТ ШАГА 5 ===
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              a.current!.author,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: kAccent,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (a.isLoadingStream)
                        const Padding(
                          padding: EdgeInsets.all(10),
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: kAccent,
                            ),
                          ),
                        )
                      else
                        Container(
                          decoration: const BoxDecoration(
                            color: kAccent,
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                            padding: EdgeInsets.zero,
                            icon: Icon(
                              a.player.playing
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: Colors.black,
                              size: 24,
                            ),
                            onPressed: a.toggle,
                          ),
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
                  Icons.person_rounded,
                ]
                    .asMap()
                    .entries
                    .map(
                      (e) => GestureDetector(
                        onTap: () => setState(() => _tab = e.key),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          padding: EdgeInsets.symmetric(
                            horizontal: _tab == e.key ? 22 : 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: _tab == e.key ? kAccent : Colors.transparent,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Icon(
                            e.value,
                            color: _tab == e.key ? Colors.black : Colors.white70,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
// === КОНЕЦ ШАГА 5 ===
// === НАЧАЛО ШАГА 6 (HOMESCREEN ЧАСТЬ 1) ===
class HomeScreen extends StatefulWidget {
  final VoidCallback onOpenCache;
  final VoidCallback onOpenProfile;
  const HomeScreen({
    super.key,
    required this.onOpenCache,
    required this.onOpenProfile,
  });
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool loadingWave = false;
  bool loadingChart = true;
  bool batchDownloading = false;
  String activeCategory = 'Топ месяца';
  List<Track> chartTracks = [];

  static const Map<String, String> _categories = {
    'Топ месяца': 'популярные треки 2026 топ чарт',
    'Русский рэп': 'русский рэп хиты 2026',
    'Новинки': 'новинки музыки 2026',
    'Фонк и басы': 'phonk bass хиты',
    'Зарубежные': 'global top hits 2026',
    'В машину': 'музыка в машину басы',
  };

  @override
  void initState() {
    super.initState();
    _loadCategory('Топ месяца');
  }

  Future<void> _loadCategory(String title) async {
    setState(() {
      activeCategory = title;
      loadingChart = true;
    });
    try {
      final q = _categories[title] ?? title;
      final res = await ProxyMusicService.search(q);
      if (mounted) {
        setState(() => chartTracks = res.take(15).toList());
      }
    } catch (_) {
      if (mounted) setState(() => chartTracks = []);
    } finally {
      if (mounted) setState(() => loadingChart = false);
    }
  }

  Future<void> _wave() async {
    setState(() => loadingWave = true);
    try {
      final rnd = Random();
      final liked = PrefsService.getLikedTracks();
      String query;
      if (liked.isNotEmpty && rnd.nextBool()) {
        final pick = liked[rnd.nextInt(liked.length)];
        query = '${pick.author} треки';
      } else {
        final keys = _categories.values.toList();
        query = keys[rnd.nextInt(keys.length)];
      }
      final res = await ProxyMusicService.search(query);
      final list = res.take(15).toList()..shuffle(rnd);
      if (list.isNotEmpty) {
        await AudioService.instance.playQueue(list, 0);
      } else {
        showAppSnack('Треки не найдены, попробуйте ещё раз');
      }
    } catch (_) {
      showAppSnack('Серверы музыки временно недоступны');
    } finally {
      if (mounted) setState(() => loadingWave = false);
    }
  }

  Future<void> _cacheAllVk() async {
    final vkList = PrefsService.vkTracks;
    if (vkList.isEmpty || batchDownloading) return;
    setState(() => batchDownloading = true);
    showAppSnack('Кэширование плейлиста ВК (${vkList.length} треков)...', isError: false);
    for (final t in vkList) {
      if (!mounted) break;
      await AudioService.instance.downloadVkTrack(t);
    }
    if (mounted) {
      setState(() => batchDownloading = false);
      showAppSnack('Кэширование плейлиста ВК завершено!', isError: false);
    }
  }

  void _openVkPlaylistSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: kBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final vkList = PrefsService.vkTracks;
          final a = AudioService.instance;
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.75,
            maxChildSize: 0.92,
            builder: (_, scrollCtrl) => Column(
              children: [
                const SizedBox(height: 12),
                Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Моя музыка ВК (${vkList.length})',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                      ),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: kAccent,
                          foregroundColor: Colors.black,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: batchDownloading
                            ? null
                            : () async {
                                Navigator.pop(ctx);
                                await _cacheAllVk();
                              },
                        icon: const Icon(Icons.download_for_offline_rounded, size: 18),
                        label: const Text('Скачать всё', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: scrollCtrl,
                    itemCount: vkList.length,
                    itemBuilder: (_, i) {
                      final t = vkList[i];
                      final isCached = a.cachedTracks.any(
                        (c) => c.title == t.title && c.author == t.author,
                      );
                      final isDown = a.downloading.contains(t.id);
                      return ListTile(
                        onTap: () => a.playVkTrack(vkList, i),
                        leading: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: kCard,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.music_note_rounded, color: kAccent),
                        ),
                        title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(t.author,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white60, fontSize: 12)),
                        trailing: isDown
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(strokeWidth: 2, color: kAccent),
                              )
                            : IconButton(
                                icon: Icon(
                                  isCached ? Icons.download_done_rounded : Icons.download_rounded,
                                  color: isCached ? kAccent : Colors.white70,
                                ),
                                onPressed: isCached
                                    ? null
                                    : () async {
                                        await a.downloadVkTrack(t);
                                        setSheetState(() {});
                                      },
                              ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
// === КОНЕЦ ШАГА 6 ===
// === НАЧАЛО ШАГА 7 (HOMESCREEN ВЁРСТКА) ===
  @override
  Widget build(BuildContext context) {
    final a = AudioService.instance;
    final vkCount = PrefsService.vkTracks.length;

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 220,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.topCenter,
                radius: 1.25,
                colors: [
                  kAccentOrange.withValues(alpha: 0.45),
                  kAccent.withValues(alpha: 0.14),
                  kBg,
                ],
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                GestureDetector(
                  onTap: loadingWave ? null : _wave,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                    decoration: BoxDecoration(
                      color: kCard.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(40),
                      border: Border.all(color: kAccent.withValues(alpha: 0.4)),
                      boxShadow: [
                        BoxShadow(
                          color: kAccent.withValues(alpha: 0.25),
                          blurRadius: 24,
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: kAccent,
                          child: loadingWave
                              ? const Padding(
                                  padding: EdgeInsets.all(10),
                                  child: CircularProgressIndicator(color: Colors.black, strokeWidth: 3),
                                )
                              : const Icon(Icons.play_arrow_rounded, color: Colors.black, size: 30),
                        ),
                        const SizedBox(width: 12),
                        const Text('Моя волна',
                            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const Text('K-Sound • Бесконечный поток без VPN',
                    style: TextStyle(color: Colors.white70, fontSize: 13)),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GestureDetector(
              onTap: vkCount > 0 ? _openVkPlaylistSheet : widget.onOpenProfile,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0055CC), Color(0xFF0077FF)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0077FF).withValues(alpha: 0.3),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.music_video_rounded, color: Colors.white, size: 28),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Моя музыка ВК',
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            vkCount > 0
                                ? 'Импортировано: $vkCount треков • Нажмите, чтобы слушать или скачать'
                                : 'Нажмите, чтобы войти в ВК Музыку и забрать плейлист',
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white, size: 18),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: _tile(
                    'Офлайн-кэш',
                    '${a.cachedTracks.length} треков',
                    Icons.offline_pin_rounded,
                    widget.onOpenCache,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _tile(
                    'Микс дня',
                    'Собрать поток',
                    Icons.auto_awesome_rounded,
                    loadingWave ? () {} : _wave,
                  ),
                ),
              ],
            ),
          ),

          const Padding(
            padding: EdgeInsets.fromLTRB(16, 22, 16, 10),
            child: Text('Чарты и подборки',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          ),

          SizedBox(
            height: 42,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: _categories.keys.map((cat) {
                final selected = activeCategory == cat;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    selected: selected,
                    selectedColor: kAccent,
                    backgroundColor: kCard,
                    label: Text(
                      cat,
                      style: TextStyle(
                        color: selected ? Colors.black : Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    onSelected: (_) => _loadCategory(cat),
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 10),
          if (loadingChart)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator(color: kAccent)),
            )
          else if (chartTracks.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Text('Не удалось загрузить подборку', style: TextStyle(color: Colors.white54)),
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: chartTracks.length,
              itemBuilder: (_, i) {
                final t = chartTracks[i];
                final isCached = a.cachedTracks.any((c) => c.id == t.id);
                final isDown = a.downloading.contains(t.id);
                final isPlaying = a.current?.id == t.id;

                return ListTile(
                  onTap: () => a.playQueue(chartTracks, i),
                  leading: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 24,
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(
                            color: i < 3 ? kAccent : Colors.white54,
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: CachedNetworkImage(
                          imageUrl: t.thumbnail,
                          width: 46,
                          height: 46,
                          fit: BoxFit.cover,
                          placeholder: (_, __) => Container(
                            width: 46,
                            height: 46,
                            color: kCard,
                            child: const Icon(Icons.music_note, color: kAccent),
                          ),
                          errorWidget: (_, __, ___) => Container(
                            width: 46,
                            height: 46,
                            color: kCard,
                            child: const Icon(Icons.music_note, color: kAccent),
                          ),
                        ),
                      ),
                    ],
                  ),
                  title: Text(
// === ХВОСТ ШАГА 7 ===
                    t.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: isPlaying ? kAccent : Colors.white,
                    ),
                  ),
                  subtitle: Text(
                    t.author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                  trailing: isDown
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2, color: kAccent),
                        )
                      : IconButton(
                          icon: Icon(
                            isCached ? Icons.download_done_rounded : Icons.download_rounded,
                            color: isCached ? kAccent : Colors.white70,
                          ),
                          onPressed: isCached ? null : () => a.downloadTrack(t),
                        ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _tile(String t, String sub, IconData ic, VoidCallback tap) => GestureDetector(
        onTap: tap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: kCard,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(ic, color: kAccent, size: 28),
              const SizedBox(height: 10),
              Text(t, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              Text(sub, style: const TextStyle(color: Colors.white54, fontSize: 12)),
            ],
          ),
        ),
      );
}
// === КОНЕЦ ШАГА 7 (MAIN.DART ГОТОВ) ===
