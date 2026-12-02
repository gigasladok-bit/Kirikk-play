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
              kAccentOrange.withValues(alpha: 0.22),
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
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            colors: [kAccent, kAccentOrange],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: kAccent.withValues(alpha: 0.45),
                              blurRadius: 28,
                              spreadRadius: 4,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.graphic_eq_rounded,
                          size: 52,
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
                          fontSize: 36,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 4,
                          shadows: [
                            Shadow(
                              color: kAccent.withValues(alpha: 0.85),
                              blurRadius: 22,
                            ),
                            Shadow(
                              color: kAccentOrange.withValues(alpha: 0.65),
                              blurRadius: 36,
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
                decoration: BoxDecoration(
                    color: kNavBg, borderRadius: BorderRadius.circular(18)),
                child: Row(
                  children: [
                    ClipOval(
                      child: CachedNetworkImage(
                        imageUrl: a.current!.thumbnail,
                        width: 42,
                        height: 42,
                        fit: BoxFit.cover,
                        placeholder: (_, __) => Container(
                          width: 42,
                          height: 42,
                          color: kCard,
                          child: const Icon(Icons.music_note, color: kAccent, size: 20),
                        ),
                        errorWidget: (_, __, ___) => Container(
                          width: 42,
                          height: 42,
                          color: kCard,
                          child: const Icon(Icons.music_note, color: kAccent, size: 20),
                        ),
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
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 13)),
                          Text(a.current!.author,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  const TextStyle(color: kAccent, fontSize: 11)),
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
                              strokeWidth: 2, color: kAccent),
                        ),
                      )
                    else
                      IconButton(
                        icon: Icon(
                          a.player.playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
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
                            color:
                                _tab == e.key ? Colors.white : Colors.transparent,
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

  static const List<String> _waveQueries = [
    'новинки музыки 2026',
    'русский рэп хиты',
    'популярные треки',
    'зарубежные хиты',
    'топ чарт музыка',
  ];

  Future<void> _wave() async {
    setState(() => loading = true);
    try {
      final rnd = Random();
      final liked = PrefsService.getLikedTracks();
      String query;
      if (liked.isNotEmpty && rnd.nextBool()) {
        final pick = liked[rnd.nextInt(liked.length)];
        query = '${pick.author} треки';
      } else {
        query = _waveQueries[rnd.nextInt(_waveQueries.length)];
      }

      final res = await ProxyMusicService.search(query)
          .timeout(const Duration(seconds: 6));
      final list = res.take(15).toList()..shuffle(rnd);
      if (list.isNotEmpty) {
        await AudioService.instance.playQueue(list, 0);
      } else {
        showAppSnack('Треки не найдены, попробуйте ещё раз');
      }
    } catch (_) {
      showAppSnack('Не удалось подключиться к серверу музыки, проверьте интернет');
    } finally {
      if (mounted) setState(() => loading = false);
    }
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
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: CircularProgressIndicator(
                                  color: Colors.black, strokeWidth: 3),
                            )
                          : const Icon(Icons.play_arrow_rounded,
                              color: Colors.black, size: 34),
                    ),
                    const SizedBox(width: 12),
                    const Text('Моя волна',
                        style: TextStyle(
                            fontSize: 30, fontWeight: FontWeight.w900)),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const Text('K-Sound • Бесконечный поток',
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
            _tile('Скачанное', '${a.cachedTracks.length} треков',
                Icons.download_rounded, widget.onOpenCache),
            _tile('Микс дня', 'Слушать', Icons.auto_awesome_rounded,
                loading ? () {} : _wave),
          ],
        ),
      ],
    );
  }

  Widget _tile(String t, String sub, IconData ic, VoidCallback tap) =>
      GestureDetector(
        onTap: tap,
        child: Container(
          width: 160,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
              color: kCard, borderRadius: BorderRadius.circular(20)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(ic, color: kAccent, size: 28),
              const SizedBox(height: 12),
              Text(t,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 16)),
              Text(sub,
                  style: const TextStyle(color: Colors.white54, fontSize: 12)),
            ],
          ),
        ),
      );
}
// END OF FILE
