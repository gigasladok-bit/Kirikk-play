// === НАЧАЛО lib/home_and_search.dart ===
import 'package:flutter/material.dart';

import 'engine.dart';
import 'models.dart';
import 'player_and_filters.dart';
import 'widgets.dart';

// ────────────────────────── Экран 1: Главная ──────────────────────────
class HomeScreen extends StatefulWidget {
  final AppEngine engine;
  final void Function(Track track, List<Track> queue, String from) onPlay;
  final VoidCallback? onOpenPlayer;
  final VoidCallback? onOpenLiked;
  final VoidCallback? onOpenDownloaded;
  final VoidCallback? onOpenMix;
  final VoidCallback? onOpenVkImport;
  final void Function(PlaylistItem p)? onOpenPlaylist;

  const HomeScreen({
    super.key,
    required this.engine,
    required this.onPlay,
    this.onOpenPlayer,
    this.onOpenLiked,
    this.onOpenDownloaded,
    this.onOpenMix,
    this.onOpenVkImport,
    this.onOpenPlaylist,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  AppEngine get e => widget.engine;

  Future<void> _startRecommendations() async {
    await e.startRecommendations();
    if (e.current != null) {
      final VoidCallback? cb = widget.onOpenPlayer;
      if (cb != null) {
        Future<void>.delayed(const Duration(milliseconds: 400), cb);
      }
    }
  }

  PlaylistItem? _vkPlaylist() {
    for (final PlaylistItem p in e.playlists) {
      if (p.isVkImported) return p;
    }
    return null;
  }

  PlaylistItem? _downloadedPlaylist() {
    for (final PlaylistItem p in e.playlists) {
      if (p.name == 'Скачанное') return p;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: e,
      builder: (BuildContext ctx, Widget? _) {
        return CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: <Widget>[
            SliverToBoxAdapter(child: _header()),
            SliverToBoxAdapter(child: _recBlock()),
            SliverToBoxAdapter(child: _quickAccess()),
            SliverToBoxAdapter(
              child: _ChartsSection(
                engine: e,
                onPlay: widget.onPlay,
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 140)),
          ],
        );
      },
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
      child: Row(
        children: <Widget>[
          const MatrixBadgeIcon(size: 40, letter: 'K'),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'K-SOUND',
                  style: TextStyle(
                    color: kNothingTextPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.6,
                  ),
                ),
                Text(
                  e.nick.isEmpty ? 'Привет!' : 'Привет, ${e.nick}',
                  style: const TextStyle(
                    color: kNothingTextMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          BouncyTap(
            onTap: () {
              final PlaylistItem? p = _downloadedPlaylist();
              if (p != null && widget.onOpenPlaylist != null) {
                widget.onOpenPlaylist!(p);
              } else {
                widget.onOpenDownloaded?.call();
              }
            },
            scale: 0.9,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: kNothingCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: kNothingBorder),
              ),
              child: const Icon(Icons.download_done_rounded,
                  color: kNothingTextSecondary, size: 20),
            ),
          ),
        ],
      ),
    );
  }

  Widget _recBlock() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          BouncyTap(
            onTap: _startRecommendations,
            scale: 0.97,
            child: Container(
              height: 72,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: kNothingRed,
                borderRadius: BorderRadius.circular(22),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: kNothingRed.withValues(alpha: 0.38),
                    blurRadius: 28,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.22),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.play_arrow_rounded,
                        color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Text(
                          'Рекомендации',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.2,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Персональный поток под ваше настроение',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded,
                      color: Colors.white, size: 26),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: BouncyTap(
                  onTap: () =>
                      showRecommendationFilterSheet(context, e),
                  scale: 0.96,
                  child: Container(
                    height: 46,
                    decoration: BoxDecoration(
                      color: kNothingCard,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: kNothingBorder),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        const Icon(Icons.tune_rounded,
                            color: kNothingTextSecondary, size: 18),
                        const SizedBox(width: 8),
                        Text(
                          'Настроить · ${e.recOccupation}',
                          style: const TextStyle(
                            color: kNothingTextPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _quickAccess() {
    final PlaylistItem? vk = _vkPlaylist();
    final PlaylistItem? dl = _downloadedPlaylist();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              'БЫСТРЫЙ ДОСТУП',
              style: TextStyle(
                color: kNothingTextMuted,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.8,
              ),
            ),
          ),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: <Widget>[
              _QuickAccessTile(
                icon: Icons.favorite_rounded,
                title: 'Мне нравится',
                subtitle: '${e.liked.length} треков',
                accent: kNothingRed,
                onTap: widget.onOpenLiked,
              ),
              _QuickAccessTile(
                icon: Icons.download_done_rounded,
                title: 'Скачанное',
                subtitle: dl == null ? 'Пусто' : '${dl.count} треков',
                onTap: () {
                  if (dl != null && widget.onOpenPlaylist != null) {
                    widget.onOpenPlaylist!(dl);
                  } else {
                    widget.onOpenDownloaded?.call();
                  }
                },
              ),
              _QuickAccessTile(
                icon: Icons.auto_awesome_mosaic_rounded,
                title: 'Микс дня',
                subtitle: '4 в 1',
                collage: e.history
                    .take(4)
                    .map((Track t) => t.coverUrl)
                    .toList(),
                onTap: widget.onOpenMix,
              ),
              _QuickAccessTile(
                icon: Icons.cloud_download_rounded,
                title: 'Импорт ВК',
                subtitle: vk == null ? 'Ссылка / WebView' : '${vk.count} треков',
                accent: vk != null ? kNothingRed : null,
                onTap: () {
                  if (vk != null && widget.onOpenPlaylist != null) {
                    widget.onOpenPlaylist!(vk);
                  } else {
                    widget.onOpenVkImport?.call();
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ────────────────────────── _QuickAccessTile ──────────────────────────
class _QuickAccessTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color? accent;
  final VoidCallback? onTap;
  final List<String?>? collage;

  const _QuickAccessTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.accent,
    this.onTap,
    this.collage,
  });

  Widget _collagePreview() {
    final List<String?> urls = collage ?? const <String?>[];
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 44,
        height: 44,
        child: GridView.count(
          crossAxisCount: 2,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 1,
          crossAxisSpacing: 1,
          children: List<Widget>.generate(4, (int i) {
            final String? u = i < urls.length ? urls[i] : null;
            return TrackCoverBox(url: u, size: 21, radius: 0);
          }),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isAccent = accent != null;
    return BouncyTap(
      onTap: onTap,
      scale: 0.95,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isAccent
              ? kNothingRed.withValues(alpha: 0.10)
              : kNothingCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isAccent
                ? kNothingRed.withValues(alpha: 0.5)
                : kNothingBorder,
            width: 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            collage != null
                ? _collagePreview()
                : Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: isAccent
                          ? kNothingRed.withValues(alpha: 0.22)
                          : kNothingCardAlt,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      icon,
                      color: isAccent ? kNothingRed : kNothingTextPrimary,
                      size: 22,
                    ),
                  ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isAccent ? kNothingRed : kNothingTextPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: kNothingTextMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// === ПРОДОЛЖЕНИЕ В ЧАСТИ Б (_ChartsSection + SearchScreen) ===
// === ПРОДОЛЖЕНИЕ lib/home_and_search.dart (Часть Б) ===

// ────────────────────────── Блок 3: Чарты ──────────────────────────
class _ChartsSection extends StatefulWidget {
  final AppEngine engine;
  final void Function(Track track, List<Track> queue, String from) onPlay;

  const _ChartsSection({required this.engine, required this.onPlay});

  @override
  State<_ChartsSection> createState() => _ChartsSectionState();
}

class _ChartsSectionState extends State<_ChartsSection> {
  String _selected = NothingPresets.chartCategories.first;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.engine.loadChart(_selected);
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppEngine e = widget.engine;
    return AnimatedBuilder(
      animation: e,
      builder: (BuildContext ctx, Widget? _) {
        final List<Track> tracks = e.chartCache[_selected] ?? <Track>[];
        return Padding(
          padding: const EdgeInsets.fromLTRB(0, 18, 0, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.only(left: 20, bottom: 10),
                child: Text(
                  'ЧАРТЫ',
                  style: TextStyle(
                    color: kNothingTextMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.8,
                  ),
                ),
              ),
              SizedBox(
                height: 38,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: NothingPresets.chartCategories.length,
                  separatorBuilder: (BuildContext c, int i) =>
                      const SizedBox(width: 8),
                  itemBuilder: (BuildContext c, int i) {
                    final String cat = NothingPresets.chartCategories[i];
                    final bool active = cat == _selected;
                    return BouncyTap(
                      onTap: () {
                        setState(() => _selected = cat);
                        widget.engine.loadChart(cat);
                      },
                      scale: 0.94,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: active
                              ? kNothingRed.withValues(alpha: 0.16)
                              : kNothingCard,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: active ? kNothingRed : kNothingBorder,
                            width: 1,
                          ),
                        ),
                        child: Text(
                          cat,
                          style: TextStyle(
                            color: active
                                ? kNothingRed
                                : kNothingTextPrimary,
                            fontSize: 12,
                            fontWeight: active
                                ? FontWeight.w900
                                : FontWeight.w700,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              if (e.isLoadingChart && tracks.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(30),
                  child: Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(kNothingRed),
                      ),
                    ),
                  ),
                )
              else if (tracks.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                  child: Text(
                    'Не удалось загрузить чарт. Проверьте интернет.',
                    style: TextStyle(
                        color: kNothingTextSecondary, fontSize: 13),
                  ),
                )
              else
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: tracks.length,
                  itemBuilder: (BuildContext c, int i) {
                    final Track t = tracks[i];
                    final bool playing = widget.engine.current?.id == t.id;
                    return NothingTrackRow(
                      track: t,
                      number: i + 1,
                      isPlaying: playing,
                      isLiked: widget.engine.isLiked(t),
                      onTap: () => widget.onPlay(
                        t,
                        tracks,
                        'Чарт · $_selected',
                      ),
                      onLike: () => widget.engine.toggleLike(t),
                      onDownload: () => widget.engine.downloadTrack(t),
                      onMore: () {},
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}

// ────────────────────────── Экран поиска ──────────────────────────
class SearchScreen extends StatefulWidget {
  final AppEngine engine;
  final void Function(Track track, List<Track> queue, String from) onPlay;

  const SearchScreen({
    super.key,
    required this.engine,
    required this.onPlay,
  });

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _ctrl = TextEditingController();
  List<Track> _results = <Track>[];
  bool _loading = false;
  String _lastQuery = '';

  static const List<String> _suggestions = <String>[
    'фонк',
    'русский рэп',
    'хиты 2026',
    'басы',
    'Miyagi',
    'Instasamka',
    'популярное',
  ];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _search(String query) async {
    final String q = query.trim();
    if (q.isEmpty) return;
    setState(() {
      _loading = true;
      _lastQuery = q;
    });
    final List<Track> found =
        await widget.engine.catalog.searchMp3(q, limit: 25);
    // Догружаем обложки параллельно (пачками по 4)
    final List<Track> enriched = <Track>[];
    for (int i = 0; i < found.length; i++) {
      Track t = found[i];
      if (t.coverUrl == null) {
        final String? c =
            await widget.engine.catalog.fetchCover(t.artist, t.title);
        if (c != null) t = t.copyWith(coverUrl: c);
      }
      enriched.add(t);
      if (!mounted) return;
      if (i % 4 == 3) {
        setState(() => _results = List<Track>.from(enriched));
      }
    }
    if (!mounted) return;
    setState(() {
      _results = enriched;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.engine,
      builder: (BuildContext ctx, Widget? _) {
        return Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
              child: Row(
                children: <Widget>[
                  const MatrixBadgeIcon(size: 40, letter: 'K'),
                  const SizedBox(width: 12),
                  const Text(
                    'ПОИСК',
                    style: TextStyle(
                      color: kNothingTextPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.6,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: kNothingCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: kNothingBorder),
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.search_rounded,
                        color: kNothingTextMuted, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _ctrl,
                        style: const TextStyle(
                            color: kNothingTextPrimary, fontSize: 14),
                        cursorColor: kNothingRed,
                        textInputAction: TextInputAction.search,
                        onSubmitted: _search,
                        decoration: const InputDecoration(
                          hintText: 'Трек, артист или настроение…',
                          hintStyle: TextStyle(
                              color: kNothingTextMuted, fontSize: 14),
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                    BouncyTap(
                      onTap: () => _search(_ctrl.text),
                      scale: 0.88,
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: const BoxDecoration(
                          color: kNothingRed,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.arrow_forward_rounded,
                            color: Colors.white, size: 18),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (_results.isEmpty && !_loading)
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const Text(
                        'ПОПРОБУЙТЕ',
                        style: TextStyle(
                          color: kNothingTextMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.8,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _suggestions.map((String s) {
                          return BouncyTap(
                            onTap: () {
                              _ctrl.text = s;
                              _search(s);
                            },
                            scale: 0.94,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: kNothingCard,
                                borderRadius: BorderRadius.circular(12),
                                border:
                                    Border.all(color: kNothingBorder),
                              ),
                              child: Text(
                                s,
                                style: const TextStyle(
                                  color: kNothingTextPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 30),
                      const Center(
                        child: Icon(
                          Icons.graphic_eq_rounded,
                          color: kNothingTextMuted,
                          size: 64,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Center(
                        child: Text(
                          'Начните вводить название',
                          style: TextStyle(
                              color: kNothingTextMuted, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else if (_loading && _results.isEmpty)
              const Expanded(
                child: Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(kNothingRed),
                    ),
                  ),
                ),
              )
            else
              Expanded(
                child: Column(
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              'РЕЗУЛЬТАТЫ · $_lastQuery',
                              style: const TextStyle(
                                color: kNothingTextMuted,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.4,
                              ),
                            ),
                          ),
                          if (_loading)
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                    kNothingRed),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.only(bottom: 140),
                        itemCount: _results.length,
                        itemBuilder: (BuildContext c, int i) {
                          final Track t = _results[i];
                          return NothingTrackRow(
                            track: t,
                            number: i + 1,
                            isPlaying: widget.engine.current?.id == t.id,
                            isLiked: widget.engine.isLiked(t),
                            onTap: () =>
                                widget.onPlay(t, _results, 'Поиск'),
                            onLike: () => widget.engine.toggleLike(t),
                            onDownload: () =>
                                widget.engine.downloadTrack(t),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
// === КОНЕЦ lib/home_and_search.dart ===
