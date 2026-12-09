// === НАЧАЛО lib/main.dart ===
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'engine.dart';
import 'home_and_search.dart';
import 'library_profile_artist.dart';
import 'models.dart';
import 'player_and_filters.dart';
import 'widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: kNothingBg,
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  final KSoundIslandHandler island = await AudioService.init(
    builder: () => KSoundIslandHandler(),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.kirikk.ksound.audio',
      androidNotificationChannelName: 'K-Sound Playback',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
    ),
  );

  final AppEngine engine = AppEngine(catalog: MusicCatalogService.instance, island: island);
  await engine.init();

  runApp(KSoundNothingApp(engine: engine));
}

class KSoundNothingApp extends StatelessWidget {
  final AppEngine engine;
  const KSoundNothingApp({super.key, required this.engine});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'K-Sound',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: kNothingBg,
        colorScheme: const ColorScheme.dark(primary: kNothingRed, secondary: kNothingRed, surface: kNothingCard, onSurface: kNothingTextPrimary, onPrimary: Colors.white),
        fontFamily: 'Roboto',
        splashFactory: NoSplash.splashFactory,
        textSelectionTheme: const TextSelectionThemeData(cursorColor: kNothingRed, selectionColor: kNothingRed, selectionHandleColor: kNothingRed),
      ),
      home: _AuthGate(engine: engine),
    );
  }
}

// Гейт, проверяющий регистрацию
class _AuthGate extends StatelessWidget {
  final AppEngine engine;
  const _AuthGate({required this.engine});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: engine,
      builder: (context, _) {
        if (!engine.isReady) return const Scaffold(body: Center(child: CircularProgressIndicator(color: kNothingRed)));
        if (!engine.isRegistered) return _RegistrationScreen(engine: engine);
        return RootShell(engine: engine);
      },
    );
  }
}

// ────────────────────────── Экран регистрации ──────────────────────────
class _RegistrationScreen extends StatefulWidget {
  final AppEngine engine;
  const _RegistrationScreen({required this.engine});

  @override
  State<_RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<_RegistrationScreen> {
  final TextEditingController _nickCtrl = TextEditingController();
  final TextEditingController _userCtrl = TextEditingController();
  String? _error;

  void _register() async {
    final error = await widget.engine.registerUser(_nickCtrl.text, _userCtrl.text);
    if (error != null) {
      setState(() => _error = error);
    }
  }

  @override
  void dispose() {
    _nickCtrl.dispose();
    _userCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kNothingBg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Center(child: MatrixBadgeIcon(size: 80, letter: 'K', showDot: true)),
              const SizedBox(height: 24),
              const Text('СОЗДАТЬ ПРОФИЛЬ', textAlign: TextAlign.center, style: TextStyle(color: kNothingTextPrimary, fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 2)),
              const SizedBox(height: 8),
              const Text('Придумайте свой уникальный ник', textAlign: TextAlign.center, style: TextStyle(color: kNothingTextMuted, fontSize: 13)),
              const SizedBox(height: 32),
              
              TextField(
                controller: _nickCtrl,
                style: const TextStyle(color: kNothingTextPrimary),
                cursorColor: kNothingRed,
                decoration: InputDecoration(
                  labelText: 'Отображаемое имя (например, KIRIKK)',
                  labelStyle: const TextStyle(color: kNothingTextMuted),
                  filled: true,
                  fillColor: kNothingCard,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _userCtrl,
                style: const TextStyle(color: kNothingTextPrimary),
                cursorColor: kNothingRed,
                decoration: InputDecoration(
                  labelText: '@username (только латиница)',
                  labelStyle: const TextStyle(color: kNothingTextMuted),
                  prefixText: '@',
                  prefixStyle: const TextStyle(color: kNothingRed, fontWeight: FontWeight.bold),
                  filled: true,
                  fillColor: kNothingCard,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: kNothingRed, fontSize: 12, fontWeight: FontWeight.w700)),
              ],
              const SizedBox(height: 24),
              BouncyTap(
                onTap: _register,
                child: Container(
                  height: 54,
                  decoration: BoxDecoration(color: kNothingRed, borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: kNothingRed.withValues(alpha: 0.4), blurRadius: 20, offset: const Offset(0, 8))]),
                  child: const Center(child: Text('ЗАРЕГИСТРИРОВАТЬСЯ', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900, letterSpacing: 1.2))),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ────────────────────────── Корневой контейнер ──────────────────────────
class RootShell extends StatefulWidget {
  final AppEngine engine;
  const RootShell({super.key, required this.engine});
  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  AppEngine get e => widget.engine;
  int _tab = 0;
  bool _booting = true;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 2400), () { if (mounted) setState(() => _booting = false); });
  }

  void _onPlay(Track t, List<Track> queue, String from) => e.playTrack(t, queue: queue, from: from);

  void _openPlayer() {
    if (e.current == null) return;
    showFullPlayerSheet(context, e, onArtistTap: (String name) => showArtistPage(context, e, name, onPlay: _onPlay));
  }

  void _openChat() => showKChatSheet(context, e);

  void _openPlaylist(PlaylistItem p) {
    showModalBottomSheet<void>(context: context, isScrollControlled: true, backgroundColor: Colors.transparent, barrierColor: Colors.black.withValues(alpha: 0.8), builder: (BuildContext ctx) => PlaylistViewSheet(engine: e, playlist: p, onPlay: _onPlay));
  }

  Widget _page() {
    switch (_tab) {
      case 1: return SearchScreen(engine: e, onPlay: _onPlay);
      case 2: return LibraryScreen(engine: e, onPlay: _onPlay, onOpenPlaylist: _openPlaylist, onOpenVkImport: () => showModalBottomSheet<void>(context: context, isScrollControlled: true, backgroundColor: Colors.transparent, builder: (ctx) => VkDualImportSheet(engine: e)));
      case 3: return ProfileScreen(engine: e, onPlay: _onPlay, onOpenPlaylist: _openPlaylist);
      default:
        return HomeScreen(
          engine: e, onPlay: _onPlay, onOpenPlayer: _openPlayer,
          onOpenLiked: () => showModalBottomSheet<void>(context: context, isScrollControlled: true, backgroundColor: Colors.transparent, builder: (ctx) => PlaylistViewSheet.tracks(engine: e, customTitle: 'Мне нравится', customTracks: e.liked, onPlay: _onPlay)),
          onOpenDownloaded: () {
            final List<Track> dl = <Track>[];
            for (final PlaylistItem p in e.playlists) { if (p.name == 'Скачанное' || p.name == 'С телефона') dl.addAll(p.tracks); }
            showModalBottomSheet<void>(context: context, isScrollControlled: true, backgroundColor: Colors.transparent, builder: (ctx) => PlaylistViewSheet.tracks(engine: e, customTitle: 'Скачанное', customTracks: dl, onPlay: _onPlay));
          },
          onOpenMix: () { final List<Track> mix = <Track>[...e.history.take(8), ...e.liked.take(8)]; if (mix.isEmpty) return; e.playTrack(mix.first, queue: mix, from: 'Микс дня'); _openPlayer(); },
          onOpenVkImport: () => showModalBottomSheet<void>(context: context, isScrollControlled: true, backgroundColor: Colors.transparent, builder: (ctx) => VkDualImportSheet(engine: e)),
          onOpenPlaylist: _openPlaylist,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: e,
      builder: (BuildContext ctx, Widget? _) {
        return Scaffold(
          backgroundColor: kNothingBg,
          resizeToAvoidBottomInset: false,
          body: Stack(
            children: <Widget>[
              Positioned.fill(child: AnimatedSwitcher(duration: const Duration(milliseconds: 400), child: _booting ? const _SplashScreen(key: ValueKey<String>('splash')) : KeyedSubtree(key: const ValueKey<String>('shell'), child: _body()))),
              if (!_booting) SafeArea(bottom: false, child: Padding(padding: const EdgeInsets.only(top: 6), child: Align(alignment: Alignment.topCenter, child: KIslandPill(track: e.current, isPlaying: e.isPlaying, onTap: _openPlayer)))),
            ],
          ),
        );
      },
    );
  }

  Widget _body() {
    final double bottomInset = MediaQuery.of(context).padding.bottom + 100;
    return Stack(
      children: <Widget>[
        Positioned.fill(child: IndexedStack(index: _tab, children: <Widget>[
          KeyedSubtree(key: const ValueKey<String>('home'), child: _tab == 0 ? _page() : _pageForTab(0)),
          KeyedSubtree(key: const ValueKey<String>('search'), child: _tab == 1 ? _page() : _pageForTab(1)),
          KeyedSubtree(key: const ValueKey<String>('library'), child: _tab == 2 ? _page() : _pageForTab(2)),
          KeyedSubtree(key: const ValueKey<String>('profile'), child: _tab == 3 ? _page() : _pageForTab(3)),
        ])),
        if (e.current != null) Positioned(left: 14, right: 14, bottom: bottomInset + 6, child: _MiniPlayer(engine: e, onOpen: _openPlayer)),
        Positioned(
          left: 14, right: 14, bottom: MediaQuery.of(context).padding.bottom + 14,
          child: Row(
            children: <Widget>[
              Expanded(child: _NavCapsule(current: _tab, onSelect: (int i) => setState(() => _tab = i))),
              const SizedBox(width: 10),
              BouncyTap(onTap: _openChat, scale: 0.88, child: Container(width: 58, height: 58, decoration: BoxDecoration(color: kNothingRed, shape: BoxShape.circle, boxShadow: <BoxShadow>[BoxShadow(color: kNothingRed.withValues(alpha: 0.45), blurRadius: 22, offset: const Offset(0, 8))]), child: const Icon(Icons.chat_bubble_rounded, color: Colors.white, size: 24))),
            ],
          ),
        ),
      ],
    );
  }

  Widget _pageForTab(int i) {
    if (i == 0) return HomeScreen(engine: e, onPlay: _onPlay, onOpenPlayer: _openPlayer, onOpenLiked: () {}, onOpenDownloaded: () {}, onOpenMix: () {}, onOpenVkImport: () {}, onOpenPlaylist: _openPlaylist);
    if (i == 1) return SearchScreen(engine: e, onPlay: _onPlay);
    if (i == 2) return LibraryScreen(engine: e, onPlay: _onPlay, onOpenPlaylist: _openPlaylist, onOpenVkImport: () {});
    return ProfileScreen(engine: e, onPlay: _onPlay, onOpenPlaylist: _openPlaylist);
  }
}

class _SplashScreen extends StatefulWidget {
  const _SplashScreen({super.key});
  @override State<_SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<_SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  @override void initState() { super.initState(); _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..forward(); }
  @override void dispose() { _c.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black, alignment: Alignment.center,
      child: AnimatedBuilder(animation: _c, builder: (BuildContext _, Widget? __) {
        final double t = _c.value;
        final double scale = 0.85 + 0.15 * Curves.easeOutBack.transform(t.clamp(0.0, 1.0));
        final double dotAlpha = ((t - 0.35) / 0.4).clamp(0.0, 1.0);
        final double labelAlpha = ((t - 0.55) / 0.45).clamp(0.0, 1.0);
        return Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
          Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: <Widget>[
            Transform.scale(scale: scale, child: Opacity(opacity: t.clamp(0.0, 1.0), child: const Text('K', style: TextStyle(color: kNothingTextPrimary, fontSize: 140, fontWeight: FontWeight.w900, height: 1.0, letterSpacing: -4)))),
            Positioned(right: 10, top: 20, child: Opacity(opacity: dotAlpha, child: Container(width: 16, height: 16, decoration: BoxDecoration(color: kNothingRed, shape: BoxShape.circle, boxShadow: <BoxShadow>[BoxShadow(color: kNothingRed.withValues(alpha: 0.7), blurRadius: 18, spreadRadius: 2)])))),
          ]),
          const SizedBox(height: 24),
          Opacity(opacity: labelAlpha, child: const Text('DEVELOPER KIRIKK', style: TextStyle(color: kNothingTextSecondary, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 6))),
        ]);
      }),
    );
  }
}

class _NavCapsule extends StatelessWidget {
  final int current; final void Function(int) onSelect;
  const _NavCapsule({required this.current, required this.onSelect});
  static const List<IconData> _icons = <IconData>[Icons.home_filled, Icons.search_rounded, Icons.library_music_rounded, Icons.person_rounded];
  @override Widget build(BuildContext context) {
    return NothingGlass(blur: 26, radius: 30, tint: Colors.black, padding: const EdgeInsets.all(6), child: SizedBox(height: 46, child: Row(children: List<Widget>.generate(_icons.length, (int i) {
      final bool active = i == current;
      return Expanded(child: BouncyTap(onTap: () => onSelect(i), scale: 0.88, child: AnimatedContainer(duration: const Duration(milliseconds: 200), decoration: BoxDecoration(color: active ? kNothingRed.withValues(alpha: 0.18) : Colors.transparent, borderRadius: BorderRadius.circular(20)), child: Center(child: Icon(_icons[i], color: active ? kNothingRed : kNothingTextSecondary, size: 22)))));
    }))));
  }
}

class _MiniPlayer extends StatelessWidget {
  final AppEngine engine; final VoidCallback onOpen;
  const _MiniPlayer({required this.engine, required this.onOpen});
  @override Widget build(BuildContext context) {
    final Track? t = engine.current;
    if (t == null) return const SizedBox.shrink();
    final double prog = engine.total.inMilliseconds == 0 ? 0 : (engine.position.inMilliseconds / engine.total.inMilliseconds).clamp(0.0, 1.0);
    return BouncyTap(onTap: onOpen, scale: 0.98, child: NothingGlass(blur: 24, radius: 22, tint: Colors.black, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8), child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
      Row(children: <Widget>[
        TrackCoverBox(url: t.coverUrl, size: 42, radius: 12),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: <Widget>[
          Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kNothingTextPrimary, fontSize: 13, fontWeight: FontWeight.w800)),
          const SizedBox(height: 1),
          Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kNothingTextMuted, fontSize: 11, fontWeight: FontWeight.w600)),
        ])),
        const SizedBox(width: 8),
        BouncyTap(onTap: engine.togglePlay, scale: 0.85, child: Container(width: 38, height: 38, decoration: const BoxDecoration(color: kNothingRed, shape: BoxShape.circle), child: Icon(engine.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 22))),
        const SizedBox(width: 4),
        BouncyTap(onTap: engine.next, scale: 0.85, child: const SizedBox(width: 38, height: 38, child: Icon(Icons.skip_next_rounded, color: kNothingTextPrimary, size: 24))),
      ]),
      const SizedBox(height: 6),
      ClipRRect(borderRadius: BorderRadius.circular(2), child: LinearProgressIndicator(value: prog, minHeight: 2, backgroundColor: Colors.white.withValues(alpha: 0.10), valueColor: const AlwaysStoppedAnimation<Color>(kNothingRed))),
    ])));
  }
}

class PlaylistViewSheet extends StatelessWidget {
  final AppEngine engine; final PlaylistItem? playlist; final String? customTitle; final List<Track>? customTracks; final void Function(Track, List<Track>, String) onPlay;
  const PlaylistViewSheet({super.key, required this.engine, required PlaylistItem this.playlist, required this.onPlay}) : customTitle = null, customTracks = null;
  const PlaylistViewSheet.tracks({super.key, required this.engine, required String this.customTitle, required List<Track> this.customTracks, required this.onPlay}) : playlist = null;

  String get _title => playlist?.name ?? customTitle ?? 'Плейлист';
  List<Track> get _tracks => playlist?.tracks ?? customTracks ?? <Track>[];

  @override Widget build(BuildContext context) {
    return AnimatedBuilder(animation: engine, builder: (BuildContext ctx, Widget? _) {
      final List<Track> tracks = _tracks;
      return Container(
        height: MediaQuery.of(context).size.height * 0.92, decoration: const BoxDecoration(color: kNothingBg, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        child: SafeArea(top: false, child: Column(children: <Widget>[
          const SizedBox(height: 10), Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: kNothingBorder, borderRadius: BorderRadius.circular(2)))), const SizedBox(height: 14),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Row(children: <Widget>[
            TrackCoverBox(url: playlist?.collageCover ?? (tracks.isNotEmpty ? tracks.first.coverUrl : null), size: 64, radius: 14), const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
              Text(_title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kNothingTextPrimary, fontSize: 18, fontWeight: FontWeight.w900)),
              const SizedBox(height: 2), Text('${tracks.length} треков', style: const TextStyle(color: kNothingTextMuted, fontSize: 11)),
            ])),
            BouncyTap(onTap: () => Navigator.of(context).pop(), scale: 0.9, child: const Icon(Icons.close_rounded, color: kNothingTextSecondary)),
          ])),
          const SizedBox(height: 12),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Row(children: <Widget>[
            Expanded(child: BouncyTap(onTap: tracks.isEmpty ? null : () { onPlay(tracks.first, tracks, _title); Navigator.of(context).pop(); }, scale: 0.96, child: Container(height: 46, decoration: BoxDecoration(color: tracks.isEmpty ? kNothingCardAlt : kNothingRed, borderRadius: BorderRadius.circular(14)), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: <Widget>[Icon(Icons.play_arrow_rounded, color: tracks.isEmpty ? kNothingTextMuted : Colors.white, size: 20), const SizedBox(width: 6), Text('Слушать', style: TextStyle(color: tracks.isEmpty ? kNothingTextMuted : Colors.white, fontSize: 13, fontWeight: FontWeight.w900))])))),
          ])),
          const SizedBox(height: 12),
          Expanded(child: tracks.isEmpty ? const Center(child: Text('Плейлист пуст', style: TextStyle(color: kNothingTextSecondary))) : ListView.builder(padding: const EdgeInsets.only(bottom: 20), itemCount: tracks.length, itemBuilder: (BuildContext c, int i) {
            final Track t = tracks[i];
            return NothingTrackRow(track: t, number: i + 1, isPlaying: engine.current?.id == t.id, isLiked: engine.isLiked(t), onTap: () { onPlay(t, tracks, _title); Navigator.of(context).pop(); }, onLike: () => engine.toggleLike(t), onDownload: () => engine.downloadTrack(t));
          })),
        ])),
      );
    });
  }
}
// === КОНЕЦ lib/main.dart ===
