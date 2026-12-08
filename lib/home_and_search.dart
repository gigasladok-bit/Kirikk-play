// === НАЧАЛО HOME_AND_SEARCH.DART ===
import 'package:flutter/material.dart';
import 'engine.dart';
import 'models.dart';
import 'player_and_filters.dart';
import 'widgets.dart';

class HomeScreen extends StatelessWidget {
  final void Function(String title, List<Track> tracks) onOpenPlaylist;
  final void Function(String artistName) onOpenArtist;

  const HomeScreen({
    super.key,
    required this.onOpenPlaylist,
    required this.onOpenArtist,
  });

  @override
  Widget build(BuildContext context) {
    final engine = AppEngine.instance;
    final current = engine.currentTrack;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 700),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.0, 0.34, 1.0],
          colors: [
            current.glowColor.withValues(alpha: 0.28),
            const Color(0xFF101013),
            kNothingBg,
          ],
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 66, 18, 165),
        children: [
          // 1. БЛОК ЗАПУСКА ПОТОКА РЕКОМЕНДАЦИЙ
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xCC16161A),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: kNothingRed,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'K-SOUND STREAM • NOTHING OS',
                      style: TextStyle(
                        color: Colors.white54,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.4,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: BouncyTap(
                        onTap: engine.startRecommendationsFlow,
                        child: Container(
                          height: 56,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.white.withValues(alpha: 0.14),
                                blurRadius: 18,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.play_arrow_rounded, color: Colors.black, size: 28),
                              const SizedBox(width: 6),
                              const Text(
                                'Рекомендации',
                                style: TextStyle(
                                  color: Colors.black,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    BouncyTap(
                      onTap: () => showRecommendationFilterSheet(context),
                      child: Container(
                        height: 56,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: kNothingCardAlt,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: kNothingBorder),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.tune_rounded, color: Colors.white, size: 20),
                            SizedBox(width: 6),
                            Text(
                              'Настроить',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Поток: ${engine.selectedActivity} • ${engine.selectedMood} • ${engine.selectedFilter}',
                  style: const TextStyle(color: Colors.white54, fontSize: 12.5),
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),

          // 2. СЕКЦИЯ «БЫСТРЫЙ ДОСТУП» (4 карточки)
          const Text(
            'БЫСТРЫЙ ДОСТУП',
            style: TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: [
              _QuickAccessTile(
                title: 'Мне нравится',
                subtitle: '${engine.likedTracks.length} треков',
                accentBg: kNothingRed,
                icon: Icons.favorite_rounded,
                onTap: () => onOpenPlaylist(
                  'Мне нравится',
                  engine.likedTracks.isNotEmpty
                      ? engine.likedTracks
                      : NothingPresets.initialTracks,
                ),
              ),
              _QuickAccessTile(
                title: 'Скачанное',
                subtitle: '${engine.downloadedTracks.length} офлайн',
                accentBg: const Color(0xFF232329),
                icon: Icons.arrow_downward_rounded,
                onTap: () => onOpenPlaylist('Скачанное', engine.downloadedTracks),
              ),
              _QuickAccessTile(
                title: 'Микс дня',
                subtitle: 'Без цензуры',
                accentBg: const Color(0xFF1C1C22),
                icon: Icons.auto_awesome_mosaic_rounded,
                collageCovers: engine.chartTracks.take(4).map((e) => e.coverUrl).toList(),
                onTap: () => onOpenPlaylist(
                  'Микс дня',
                  engine.chartTracks.isNotEmpty
                      ? engine.chartTracks
                      : NothingPresets.initialTracks,
                ),
              ),
              _QuickAccessTile(
                title: 'Импорт ВК',
                subtitle: engine.isResolvingVk
                    ? 'Оригиналы ${engine.resolveDone}/${engine.resolveTotal}'
                    : '${engine.importedVkTracks.length} треков',
                accentBg: const Color(0xFF1A222E),
                icon: Icons.cloud_sync_rounded,
                onTap: () => onOpenPlaylist('Импортированный плейлист', engine.importedVkTracks),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // 3. СЕКЦИЯ «ЧАРТЫ»
          const Text(
            'ЧАРТЫ',
            style: TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: ['Топ месяца', 'Русский рэп', 'Новинки', 'Фонк и басы'].map((tab) {
                final active = engine.activeChartTab == tab;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: BouncyTap(
                    onTap: () => engine.loadChart(tab),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: active ? Colors.white : kNothingCard,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: active ? Colors.white : kNothingBorder),
                      ),
                      child: Text(
                        tab,
                        style: TextStyle(
                          color: active ? Colors.black : Colors.white70,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),
          if (engine.isLoadingChart)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(child: CircularProgressIndicator(color: kNothingRed)),
            )
          else
            ...List.generate(engine.chartTracks.length, (i) {
              final track = engine.chartTracks[i];
              return NothingTrackRow(
                track: track,
                indexNumber: i + 1,
                onTap: () => engine.playQueue(engine.chartTracks, i),
                onArtistTap: () => onOpenArtist(track.author),
              );
            }),
        ],
      ),
    );
  }
}

class _QuickAccessTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color accentBg;
  final IconData icon;
  final List<String>? collageCovers;
  final VoidCallback onTap;

  const _QuickAccessTile({
    required this.title,
    required this.subtitle,
    required this.accentBg,
    required this.icon,
    this.collageCovers,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return BouncyTap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: kNothingCard,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: kNothingBorder),
        ),
        child: Row(
          children: [
            if (collageCovers != null && collageCovers!.length >= 4)
              SizedBox(
                width: 44,
                height: 44,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: GridView.count(
                    crossAxisCount: 2,
                    physics: const NeverScrollableScrollPhysics(),
                    children: collageCovers!
                        .take(4)
                        .map((u) => TrackCoverBox(url: u, size: 22, radius: 0))
                        .toList(),
                  ),
                ),
              )
            else
              MatrixBadgeIcon(icon: icon, bg: accentBg),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white54, fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SearchScreen extends StatefulWidget {
  final void Function(String artistName) onOpenArtist;

  const SearchScreen({super.key, required this.onOpenArtist});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _ctrl = TextEditingController();
  List<Track> _results = [];
  bool _loading = false;

  Future<void> _doSearch(String q) async {
    if (q.trim().isEmpty) return;
    setState(() => _loading = true);
    final found = await MusicCatalogService.searchTracks(q);
    if (mounted) {
      setState(() {
        _results = found;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final engine = AppEngine.instance;
    final tags = ['dabbackwood', 'Miyagi', 'MACAN', 'Скриптонит', 'Phonk 2025'];

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 66, 18, 165),
      children: [
        const Text(
          'ПОИСК БЕЗ ЦЕНЗУРЫ',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.3,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _ctrl,
          style: const TextStyle(color: Colors.white),
          textInputAction: TextInputAction.search,
          onSubmitted: _doSearch,
          decoration: InputDecoration(
            hintText: 'Трек, артист или строчка...',
            hintStyle: const TextStyle(color: Colors.white38),
            filled: true,
            fillColor: kNothingCard,
            prefixIcon: const Icon(Icons.search_rounded, color: Colors.white70),
            suffixIcon: IconButton(
              icon: const Icon(Icons.arrow_forward_rounded, color: kNothingRed),
              onPressed: () => _doSearch(_ctrl.text),
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(22),
              borderSide: const BorderSide(color: kNothingBorder),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(22),
              borderSide: const BorderSide(color: kNothingBorder),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: tags.map((tag) {
            return BouncyTap(
              onTap: () {
                _ctrl.text = tag;
                _doSearch(tag);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: kNothingCardAlt,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: kNothingBorder),
                ),
                child: Text(tag, style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 18),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator(color: kNothingRed)),
          )
        else
          ...List.generate(_results.length, (i) {
            final t = _results[i];
            return NothingTrackRow(
              track: t,
              onTap: () => engine.playQueue(_results, i),
              onArtistTap: () => widget.onOpenArtist(t.author),
            );
          }),
      ],
    );
  }
}
// === КОНЕЦ HOME_AND_SEARCH.DART ===
