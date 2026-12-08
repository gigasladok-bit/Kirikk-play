// === НАЧАЛО MAIN.DART ===
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'engine.dart';
import 'home_and_search.dart';
import 'library_profile_artist.dart';
import 'models.dart';
import 'player_and_filters.dart';
import 'widgets.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: kNothingBg,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  await AppEngine.instance.init();
  runApp(const KSoundNothingApp());
}

class KSoundNothingApp extends StatelessWidget {
  const KSoundNothingApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'K-Sound',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: kNothingBg,
        colorScheme: const ColorScheme.dark(
          primary: kNothingRed,
          secondary: Colors.white,
          surface: kNothingCard,
        ),
      ),
      home: const RootShell(),
    );
  }
}

class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _tab = 0;
  bool _showSplash = true;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _showSplash = false);
    });
  }

  void _openFullPlayer() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FullPlayerSheet(onOpenArtist: _openArtist),
    );
  }

  void _openArtist(String artistName) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ArtistPageSheet(artistName: artistName),
    );
  }

  void _openChat() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const KChatSheet(),
    );
  }

  void _openPlaylistModal(String title, List<Track> tracks) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: kNothingBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _PlaylistViewSheet(
        title: title,
        tracks: tracks,
        onOpenArtist: _openArtist,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_showSplash) {
      return Scaffold(
        backgroundColor: kNothingBg,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: kNothingCard,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: kNothingBorder),
                ),
                alignment: Alignment.center,
                child: const Text(
                  'K',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 38,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: kNothingRed,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'DEVELOPER KIRIKK',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 3.0,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return AnimatedBuilder(
      animation: AppEngine.instance,
      builder: (context, _) {
        final engine = AppEngine.instance;
        final current = engine.currentTrack;

        final screens = [
          HomeScreen(
            onOpenPlaylist: _openPlaylistModal,
            onOpenArtist: _openArtist,
          ),
          SearchScreen(onOpenArtist: _openArtist),
          LibraryScreen(
            onOpenPlaylist: _openPlaylistModal,
            onOpenArtist: _openArtist,
          ),
          ProfileScreen(onOpenPlaylist: _openPlaylistModal),
        ];

        return Scaffold(
          backgroundColor: kNothingBg,
          body: Stack(
            children: [
              IndexedStack(index: _tab, children: screens),

              // Верхний динамический островок (K-Island)
              Positioned(
                top: MediaQuery.of(context).padding.top + 8,
                left: 0,
                right: 0,
                child: Center(child: KIslandPill(onTap: _openFullPlayer)),
              ),

              // Всплывающее уведомление Nothing OS
              if (engine.snackBanner != null)
                Positioned(
                  top: MediaQuery.of(context).padding.top + 54,
                  left: 22,
                  right: 22,
                  child: Center(
                    child: NothingGlass(
                      borderRadius: 18,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: kNothingRed,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              engine.snackBanner!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              // Нижний блок: плавающий мини-плеер + капсула навигации + круглая кнопка чата справа
              Positioned(
                left: 14,
                right: 14,
                bottom: MediaQuery.of(context).padding.bottom + 12,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Плавающий стеклянный мини-плеер
                    BouncyTap(
                      onTap: _openFullPlayer,
                      child: NothingGlass(
                        borderRadius: 24,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        child: Row(
                          children: [
                            Hero(
                              tag: 'player_cover_${current.id}',
                              child: TrackCoverBox(
                                url: current.coverUrl,
                                size: 42,
                                radius: 13,
                                glowColor: current.glowColor,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    current.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    current.author,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white54,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: engine.isLoadingStream
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        color: kNothingRed,
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Icon(
                                      engine.isPlaying
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                      color: Colors.white,
                                      size: 28,
                                    ),
                              onPressed: engine.togglePlay,
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.skip_next_rounded,
                                color: Colors.white70,
                                size: 26,
                              ),
                              onPressed: engine.nextTrack,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: NothingGlass(
                            borderRadius: 28,
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                _navItem(0, Icons.home_rounded, 'Главная'),
                                _navItem(1, Icons.search_rounded, 'Поиск'),
                                _navItem(2, Icons.library_music_rounded, 'Медиатека'),
                                _navItem(3, Icons.person_rounded, 'Профиль'),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        BouncyTap(
                          onTap: _openChat,
                          child: NothingGlass(
                            borderRadius: 28,
                            padding: const EdgeInsets.all(15),
                            child: const Icon(
                              Icons.chat_bubble_outline_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _navItem(int index, IconData icon, String label) {
    final active = _tab == index;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _tab = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(horizontal: active ? 13 : 10, vertical: 8),
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: active ? Colors.black : Colors.white60,
              size: 20,
            ),
            if (active) ...[
              const SizedBox(width: 5),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.black,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PlaylistViewSheet extends StatelessWidget {
  final String title;
  final List<Track> tracks;
  final void Function(String artistName) onOpenArtist;

  const _PlaylistViewSheet({
    required this.title,
    required this.tracks,
    required this.onOpenArtist,
  });

  @override
  Widget build(BuildContext context) {
    final engine = AppEngine.instance;
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.84,
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Треков: ${tracks.length}',
                        style: const TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                if (tracks.isNotEmpty)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kNothingRed,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                    onPressed: () async {
                      for (final t in tracks) {
                        await engine.downloadTrack(t);
                      }
                    },
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: const Text('Скачать всё', style: TextStyle(fontSize: 12)),
                  ),
              ],
            ),
          ),
          Expanded(
            child: tracks.isEmpty
                ? const Center(
                    child: Text(
                      'В этом списке пока нет треков',
                      style: TextStyle(color: Colors.white54),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                    itemCount: tracks.length,
                    itemBuilder: (_, i) {
                      final t = tracks[i];
                      return NothingTrackRow(
                        track: t,
                        indexNumber: i + 1,
                        onTap: () => engine.playQueue(tracks, i),
                        onArtistTap: () {
                          Navigator.pop(context);
                          onOpenArtist(t.author);
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
// === КОНЕЦ MAIN.DART ===
