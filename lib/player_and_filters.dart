// === НАЧАЛО PLAYER_AND_FILTERS.DART ===
import 'package:flutter/material.dart';
import 'engine.dart';
import 'models.dart';
import 'widgets.dart';

// ЭКРАН 2: Шторка «Настройка рекомендаций»
void showRecommendationFilterSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setModalState) {
          final engine = AppEngine.instance;
          final activities = [
            ('Просыпаюсь', Icons.wb_sunny_outlined),
            ('В дороге', Icons.directions_car_outlined),
            ('Гуляю', Icons.directions_walk_rounded),
            ('Работаю', Icons.laptop_mac_rounded),
            ('Тренируюсь', Icons.fitness_center_rounded),
            ('Бегаю', Icons.directions_run_rounded),
            ('Вечеринка', Icons.nightlife_rounded),
            ('Засыпаю', Icons.nights_stay_outlined),
          ];
          final includes = ['Любимое', 'Незнакомое', 'Популярное'];
          final moods = ['Бодрое', 'Весёлое', 'Спокойное'];

          return Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            decoration: const BoxDecoration(
              color: Color(0xFF121215),
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              border: Border(top: BorderSide(color: kNothingBorder)),
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'НАСТРОЙКА ПОТОКА',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setModalState(() {
                            engine.selectedActivity = 'В дороге';
                            engine.selectedFilter = 'Любимое';
                            engine.selectedMood = 'Бодрое';
                          });
                        },
                        child: const Text(
                          'Сбросить',
                          style: TextStyle(color: kNothingRed, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Занятие',
                    style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 10),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: activities.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 0.92,
                    ),
                    itemBuilder: (_, i) {
                      final item = activities[i];
                      final selected = engine.selectedActivity == item.$1;
                      return GestureDetector(
                        onTap: () => setModalState(() => engine.selectedActivity = item.$1),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: selected ? kNothingRed.withValues(alpha: 0.2) : kNothingCard,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: selected ? kNothingRed : kNothingBorder,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                item.$2,
                                color: selected ? kNothingRed : Colors.white70,
                                size: 22,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                item.$1,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: selected ? Colors.white : Colors.white70,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Что включать',
                    style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  ...includes.map((opt) {
                    final checked = engine.selectedFilter == opt;
                    return GestureDetector(
                      onTap: () => setModalState(() => engine.selectedFilter = opt),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        decoration: BoxDecoration(
                          color: kNothingCard,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: checked ? kNothingRed.withValues(alpha: 0.6) : kNothingBorder,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(opt, style: const TextStyle(color: Colors.white, fontSize: 14)),
                            Icon(
                              checked ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                              color: checked ? kNothingRed : Colors.white30,
                              size: 20,
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 14),
                  const Text(
                    'Настроение',
                    style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: moods.map((m) {
                      final active = engine.selectedMood == m;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => setModalState(() => engine.selectedMood = m),
                          child: Container(
                            margin: EdgeInsets.only(right: m == moods.last ? 0 : 8),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: active ? kNothingRed : kNothingCard,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: active ? kNothingRed : kNothingBorder),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              m,
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        engine.startRecommendationsFlow();
                      },
                      child: const Text(
                        'Готово',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

// ЭКРАН 3: Полноэкранный плеер
class FullPlayerSheet extends StatelessWidget {
  final void Function(String artistName) onOpenArtist;

  const FullPlayerSheet({super.key, required this.onOpenArtist});

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppEngine.instance,
      builder: (context, _) {
        final engine = AppEngine.instance;
        final t = engine.currentTrack;
        final liked = engine.isLiked(t);
        final maxMs = engine.duration.inMilliseconds > 0
            ? engine.duration.inMilliseconds.toDouble()
            : 180000.0;
        final curMs = engine.position.inMilliseconds.toDouble().clamp(0.0, maxMs);

        return AnimatedContainer(
          duration: const Duration(milliseconds: 650),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                t.glowColor.withValues(alpha: 0.42),
                const Color(0xFF121012),
                kNothingBg,
              ],
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 18),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white, size: 30),
                        onPressed: () => Navigator.pop(context),
                      ),
                      Column(
                        children: [
                          const Text(
                            'ИГРАЕТ ИЗ',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 10,
                              letterSpacing: 1.4,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Рекомендации • ${engine.selectedActivity}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.cast_rounded, color: Colors.white70, size: 22),
                            onPressed: () => engine.notifyBanner('Поиск устройств трансляции...'),
                          ),
                          IconButton(
                            icon: const Icon(Icons.more_horiz_rounded, color: Colors.white70, size: 24),
                            onPressed: () => _showTrackOptions(context, t),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const Spacer(),
                  Hero(
                    tag: 'player_cover_${t.id}',
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: [
                          BoxShadow(
                            color: t.glowColor.withValues(alpha: 0.35),
                            blurRadius: 34,
                            offset: const Offset(0, 14),
                          ),
                        ],
                      ),
                      child: TrackCoverBox(
                        url: t.coverUrl,
                        size: MediaQuery.of(context).size.width - 56,
                        radius: 28,
                        glowColor: t.glowColor,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            MarqueeLine(
                              text: t.title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 6),
                            GestureDetector(
                              onTap: () {
                                Navigator.pop(context);
                                onOpenArtist(t.author);
                              },
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 10,
                                    backgroundColor: kNothingRed.withValues(alpha: 0.3),
                                    child: const Icon(Icons.person, size: 12, color: Colors.white),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: MarqueeLine(
                                      text: '${t.author}  •  Открыть профиль >',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.thumb_down_alt_outlined, color: Colors.white54, size: 22),
                        onPressed: () {
                          engine.notifyBanner('Трек скрыт из рекомендаций');
                          engine.nextTrack();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 3.5,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                      activeTrackColor: kNothingRed,
                      inactiveTrackColor: Colors.white24,
                      thumbColor: Colors.white,
                    ),
                    child: Slider(
                      value: curMs,
                      min: 0,
                      max: maxMs,
                      onChanged: (v) => engine.player.seek(Duration(milliseconds: v.toInt())),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(_fmt(engine.position), style: const TextStyle(color: Colors.white54, fontSize: 11.5)),
                        Text(_fmt(engine.duration), style: const TextStyle(color: Colors.white54, fontSize: 11.5)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: Icon(
                          Icons.shuffle_rounded,
                          color: engine.shuffleMode ? kNothingRed : Colors.white54,
                        ),
                        onPressed: () {
                          engine.shuffleMode = !engine.shuffleMode;
                          engine.notifyBanner(engine.shuffleMode ? 'Перемешивание ВКЛ' : 'Перемешивание ВЫКЛ');
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.skip_previous_rounded, color: Colors.white, size: 36),
                        onPressed: engine.prevTrack,
                      ),
                      BouncyTap(
                        onTap: engine.togglePlay,
                        child: Container(
                          width: 68,
                          height: 68,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: engine.isLoadingStream
                              ? const Padding(
                                  padding: EdgeInsets.all(20),
                                  child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2.5),
                                )
                              : Icon(
                                  engine.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                  color: Colors.black,
                                  size: 36,
                                ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.skip_next_rounded, color: Colors.white, size: 36),
                        onPressed: engine.nextTrack,
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.repeat_one_rounded,
                          color: engine.repeatOne ? kNothingRed : Colors.white54,
                        ),
                        onPressed: () {
                          engine.repeatOne = !engine.repeatOne;
                          engine.notifyBanner(engine.repeatOne ? 'Повтор трека ВКЛ' : 'Повтор трека ВЫКЛ');
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      NothingGlass(
                        borderRadius: 24,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        child: Row(
                          children: [
                            GestureDetector(
                              onTap: () => engine.toggleLike(t),
                              child: Row(
                                children: [
                                  Icon(
                                    liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                    color: liked ? kNothingRed : Colors.white,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    '${t.likesCount + (liked ? 1 : 0)}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 14),
                            GestureDetector(
                              onTap: () => _showLyricsOrQueue(
                                context,
                                'Комментарии (${t.commentsCount})',
                                '«Треки без цензуры звучат как надо!» — @kirikk_sound\n\n«Топовый бит и атмосфера Nothing» — @tema_beat',
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.chat_bubble_outline_rounded, color: Colors.white70, size: 19),
                                  const SizedBox(width: 5),
                                  Text(
                                    '${t.commentsCount}',
                                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      NothingGlass(
                        borderRadius: 24,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        child: Row(
                          children: [
                            GestureDetector(
                              onTap: () => _showLyricsOrQueue(context, 'Текст песни • ${t.title}', t.lyrics),
                              child: const Icon(Icons.lyrics_outlined, color: Colors.white, size: 20),
                            ),
                            const SizedBox(width: 14),
                            GestureDetector(
                              onTap: () => engine.toggleLike(t),
                              child: Icon(
                                liked ? Icons.check_circle_rounded : Icons.add_circle_outline_rounded,
                                color: liked ? kNothingRed : Colors.white,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 14),
                            GestureDetector(
                              onTap: () => _showQueueModal(context),
                              child: const Icon(Icons.queue_music_rounded, color: Colors.white, size: 21),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showTrackOptions(BuildContext context, Track t) {
    final engine = AppEngine.instance;
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF151518),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.download_rounded, color: kNothingRed),
              title: const Text('Скачать оригинал офлайн', style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                engine.downloadTrack(t);
              },
            ),
            ListTile(
              leading: const Icon(Icons.push_pin_outlined, color: Colors.white),
              title: const Text('Сделать Треком-визиткой в профиле', style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                engine.setPinTrack(t);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showLyricsOrQueue(BuildContext context, String title, String body) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF151518),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            Text(body, style: const TextStyle(color: Colors.white70, fontSize: 15, height: 1.5)),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  void _showQueueModal(BuildContext context) {
    final engine = AppEngine.instance;
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF151518),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: engine.queue.length,
        itemBuilder: (_, i) {
          final item = engine.queue[i];
          return NothingTrackRow(
            track: item,
            indexNumber: i + 1,
            onTap: () {
              Navigator.pop(context);
              engine.playQueue(engine.queue, i);
            },
          );
        },
      ),
    );
  }
}
// === КОНЕЦ PLAYER_AND_FILTERS.DART ===
