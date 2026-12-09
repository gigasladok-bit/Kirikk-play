// === НАЧАЛО lib/player_and_filters.dart ===
import 'dart:math';

import 'package:flutter/material.dart';

import 'engine.dart';
import 'models.dart';
import 'widgets.dart';

// ────────────────────────── Утилита: градиент под обложку ──────────────────────────
// Извлекаем "средний" оттенок из обложки через хэш строки URL (быстро, без image package).
// Для реального доминирующего цвета нужен image-анализ; здесь — стабильный и всегда
// контрастный Nothing-фон, чтобы плавно переливался.
List<Color> coverGradient(String? coverUrl, {bool dark = true}) {
  final String seed = coverUrl ?? 'ksound';
  int h = 0;
  for (int i = 0; i < seed.length; i++) {
    h = (h * 31 + seed.codeUnitAt(i)) & 0x7fffffff;
  }
  final double hue = (h % 360).toDouble();
  final double sat = dark ? 0.45 : 0.55;
  final double light1 = dark ? 0.16 : 0.30;
  final double light2 = dark ? 0.04 : 0.10;
  final Color c1 = HSLColor.fromAHSL(1.0, hue, sat, light1).toColor();
  final Color c2 = HSLColor.fromAHSL(1.0, (hue + 22) % 360, sat * 0.75, light2)
      .toColor();
  return <Color>[c1, c2, kNothingBg];
}

// ────────────────────────── Экран 2: Фильтр рекомендаций ──────────────────────────
Future<void> showRecommendationFilterSheet(BuildContext context, AppEngine e) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.72),
    builder: (BuildContext ctx) => _RecFilterSheet(engine: e),
  );
}

class _RecFilterSheet extends StatefulWidget {
  final AppEngine engine;
  const _RecFilterSheet({required this.engine});

  @override
  State<_RecFilterSheet> createState() => _RecFilterSheetState();
}

class _RecFilterSheetState extends State<_RecFilterSheet> {
  late String _occ;
  late String _inc;
  late String _mood;

  @override
  void initState() {
    super.initState();
    _occ = widget.engine.recOccupation;
    _inc = widget.engine.recInclude;
    _mood = widget.engine.recMood;
  }

  void _apply() {
    widget.engine.setRecOccupation(_occ);
    widget.engine.setRecInclude(_inc);
    widget.engine.setRecMood(_mood);
    Navigator.of(context).pop();
  }

  void _reset() {
    setState(() {
      _occ = 'В дороге';
      _inc = 'Любимое';
      _mood = 'Бодрое';
    });
  }

  Widget _chip({
    required String label,
    required bool active,
    required VoidCallback onTap,
    IconData? icon,
  }) {
    return BouncyTap(
      onTap: onTap,
      scale: 0.93,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: active ? kNothingRed.withValues(alpha: 0.16) : kNothingCardAlt,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: active ? kNothingRed : kNothingBorder,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon,
                  color: active ? kNothingRed : kNothingTextSecondary, size: 16),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: active ? kNothingRed : kNothingTextPrimary,
                  fontSize: 13,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const Map<String, IconData> _occIcons = <String, IconData>{
    'Просыпаюсь': Icons.wb_sunny_outlined,
    'В дороге': Icons.directions_car_outlined,
    'Гуляю': Icons.directions_walk_rounded,
    'Работаю': Icons.work_outline_rounded,
    'Тренируюсь': Icons.fitness_center_rounded,
    'Бегаю': Icons.directions_run_rounded,
    'Вечеринка': Icons.celebration_outlined,
    'Засыпаю': Icons.bedtime_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final double maxH = MediaQuery.of(context).size.height * 0.85;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: Container(
        decoration: const BoxDecoration(
          color: kNothingBg,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: kNothingBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        'Настройка рекомендаций',
                        style: TextStyle(
                          color: kNothingTextPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                    BouncyTap(
                      onTap: _reset,
                      scale: 0.9,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: kNothingCard,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: kNothingBorder),
                        ),
                        child: const Text(
                          'Сбросить',
                          style: TextStyle(
                            color: kNothingTextSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Text(
                  'ЗАНЯТИЕ',
                  style: TextStyle(
                    color: kNothingTextMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.6,
                  ),
                ),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 2.6,
                  children: NothingPresets.occupations.map((String o) {
                    return _chip(
                      label: o,
                      active: _occ == o,
                      onTap: () => setState(() => _occ = o),
                      icon: _occIcons[o] ?? Icons.circle_outlined,
                    );
                  }).toList(),
                ),
                const SizedBox(height: 22),
                const Text(
                  'ЧТО ВКЛЮЧАТЬ',
                  style: TextStyle(
                    color: kNothingTextMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.6,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: NothingPresets.includeOptions.map((String o) {
                    final bool active = _inc == o;
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: o == NothingPresets.includeOptions.last ? 0 : 8,
                        ),
                        child: _chip(
                          label: o,
                          active: active,
                          onTap: () => setState(() => _inc = o),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 22),
                const Text(
                  'НАСТРОЕНИЕ',
                  style: TextStyle(
                    color: kNothingTextMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.6,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: NothingPresets.moods.map((String m) {
                    final bool active = _mood == m;
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: m == NothingPresets.moods.last ? 0 : 8,
                        ),
                        child: _chip(
                          label: m,
                          active: active,
                          onTap: () => setState(() => _mood = m),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 24),
                BouncyTap(
                  onTap: _apply,
                  scale: 0.96,
                  child: Container(
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: kNothingRed,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: kNothingRed.withValues(alpha: 0.35),
                          blurRadius: 22,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: const Text(
                      'ГОТОВО',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.4,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// === ПРОДОЛЖЕНИЕ В ЧАСТИ Б (FullPlayerSheet) ===
// === ПРОДОЛЖЕНИЕ lib/player_and_filters.dart (Часть Б) ===

String _fmtDur(Duration d) {
  final int m = d.inMinutes;
  final int s = d.inSeconds.remainder(60);
  return '$m:${s.toString().padLeft(2, '0')}';
}

Future<void> showFullPlayerSheet(
  BuildContext context,
  AppEngine engine, {
  void Function(String artistName)? onArtistTap,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.85),
    builder: (BuildContext ctx) => FullPlayerSheet(
      engine: engine,
      onArtistTap: onArtistTap,
    ),
  );
}

// ────────────────────────── Экран 3: Полноэкранный плеер ──────────────────────────
class FullPlayerSheet extends StatefulWidget {
  final AppEngine engine;
  final void Function(String artistName)? onArtistTap;
  const FullPlayerSheet({
    super.key,
    required this.engine,
    this.onArtistTap,
  });

  @override
  State<FullPlayerSheet> createState() => _FullPlayerSheetState();
}

class _FullPlayerSheetState extends State<FullPlayerSheet> {
  double? _dragValue;

  AppEngine get _e => widget.engine;

  void _openArtist(BuildContext context, String artist) {
    Navigator.of(context).pop();
    final void Function(String)? cb = widget.onArtistTap;
    if (cb != null) {
      Future<void>.delayed(
        const Duration(milliseconds: 220),
        () => cb(artist),
      );
    }
  }

  void _openLyrics(BuildContext context, Track t) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) => _LyricsSheet(track: t),
    );
  }

  void _openQueue(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) => _QueueSheet(engine: _e),
    );
  }

  void _openComments(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) => _CommentsSheet(engine: _e),
    );
  }

  void _openAdd(BuildContext context, Track t) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) => _AddToPlaylistSheet(engine: _e, track: t),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _e,
      builder: (BuildContext ctx, Widget? _) {
        final Track? t = _e.current;
        if (t == null) return _emptyState(context);

        final List<Color> grad = coverGradient(t.coverUrl);
        final Duration pos = _e.position;
        final Duration dur = _e.total > Duration.zero
            ? _e.total
            : (t.duration ?? Duration.zero);
        final bool liked = _e.isLiked(t);
        final double maxVal = max(dur.inMilliseconds.toDouble(), 1.0);
        final double sliderVal = _dragValue ??
            min(pos.inMilliseconds.toDouble(), maxVal);
        final Duration displayPos =
            _dragValue != null
                ? Duration(milliseconds: _dragValue!.toInt())
                : pos;

        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: grad,
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _dragHandle(),
                  const SizedBox(height: 16),
                  _header(context),
                  const SizedBox(height: 24),
                  Center(
                    child: TrackCoverBox(
                      url: t.coverUrl,
                      size: min(
                        MediaQuery.of(context).size.width - 80,
                        300,
                      ),
                      radius: 28,
                      showShadow: true,
                    ),
                  ),
                  const SizedBox(height: 24),
                  _titleRow(context, t, liked),
                  const SizedBox(height: 12),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 3,
                      activeTrackColor: kNothingRed,
                      inactiveTrackColor: Colors.white.withValues(alpha: 0.15),
                      thumbColor: kNothingRed,
                      overlayColor: kNothingRed.withValues(alpha: 0.20),
                      thumbShape:
                          const RoundSliderThumbShape(enabledThumbRadius: 6),
                      overlayShape:
                          const RoundSliderOverlayShape(overlayRadius: 16),
                    ),
                    child: Slider(
                      min: 0,
                      max: maxVal,
                      value: sliderVal,
                      onChanged: (double v) =>
                          setState(() => _dragValue = v),
                      onChangeEnd: (double v) {
                        _e.seekTo(Duration(milliseconds: v.toInt()));
                        setState(() => _dragValue = null);
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(_fmtDur(displayPos), style: _tcStyle),
                        Text(_fmtDur(dur), style: _tcStyle),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  _controls(),
                  const SizedBox(height: 20),
                  _capsules(context, t, liked),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static const TextStyle _tcStyle = TextStyle(
    color: kNothingTextMuted,
    fontSize: 11,
    fontWeight: FontWeight.w600,
  );

  Widget _emptyState(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: kNothingBg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.all(24),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _dragHandle(),
            const SizedBox(height: 40),
            const Icon(Icons.music_off_rounded,
                color: kNothingTextMuted, size: 64),
            const SizedBox(height: 12),
            const Text('Ничего не воспроизводится',
                style: TextStyle(
                    color: kNothingTextSecondary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 20),
            BouncyTap(
              onTap: () => Navigator.of(context).pop(),
              scale: 0.94,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                decoration: BoxDecoration(
                  color: kNothingCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: kNothingBorder),
                ),
                child: const Text('Закрыть',
                    style: TextStyle(
                        color: kNothingTextPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _dragHandle() => Center(
        child: Container(
          width: 44,
          height: 4,
          decoration: BoxDecoration(
            color: kNothingBorder,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      );

  Widget _header(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text('ИГРАЕТ ИЗ',
                  style: TextStyle(
                      color: kNothingTextMuted,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.6)),
              const SizedBox(height: 2),
              Text(_e.playingFrom,
                  style: const TextStyle(
                      color: kNothingTextPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w800)),
            ],
          ),
        ),
        BouncyTap(
          onTap: () => Navigator.of(context).pop(),
          scale: 0.9,
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.40),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: kNothingBorder),
            ),
            child: const Icon(Icons.keyboard_arrow_down_rounded,
                color: kNothingTextPrimary),
          ),
        ),
      ],
    );
  }

  Widget _titleRow(BuildContext context, Track t, bool liked) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                height: 26,
                child: MarqueeLine(
                  text: t.title,
                  style: const TextStyle(
                    color: kNothingTextPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.4,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              BouncyTap(
                onTap: () => _openArtist(context, t.artist),
                scale: 0.96,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(t.artist,
                        style: const TextStyle(
                            color: kNothingTextSecondary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(width: 4),
                    const Icon(Icons.chevron_right_rounded,
                        color: kNothingTextMuted, size: 16),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        BouncyTap(
          onTap: _e.dislikeCurrent,
          scale: 0.85,
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: kNothingBorder),
            ),
            child: const Icon(Icons.thumb_down_alt_outlined,
                color: kNothingTextSecondary, size: 20),
          ),
        ),
      ],
    );
  }

  Widget _controls() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: <Widget>[
        _ctrlBtn(
            icon: Icons.shuffle_rounded,
            active: _e.isShuffle,
            onTap: _e.toggleShuffle,
            size: 22),
        _ctrlBtn(
            icon: Icons.skip_previous_rounded,
            active: false,
            onTap: _e.prev,
            size: 34),
        BouncyTap(
          onTap: _e.togglePlay,
          scale: 0.9,
          child: Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: kNothingRed,
              shape: BoxShape.circle,
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: kNothingRed.withValues(alpha: 0.45),
                  blurRadius: 28,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Icon(
              _e.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: Colors.white,
              size: 38,
            ),
          ),
        ),
        _ctrlBtn(
            icon: Icons.skip_next_rounded,
            active: false,
            onTap: _e.next,
            size: 34),
        _ctrlBtn(
            icon: Icons.repeat_one_rounded,
            active: _e.isRepeatOne,
            onTap: _e.toggleRepeatOne,
            size: 22),
      ],
    );
  }

  Widget _capsules(BuildContext context, Track t, bool liked) {
    return Row(
      children: <Widget>[
        Expanded(
          child: NothingGlass(
            blur: 18,
            radius: 22,
            tint: Colors.black,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: <Widget>[
                _capsuleIcon(
                  icon: liked
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: liked ? kNothingRed : kNothingTextPrimary,
                  onTap: () => _e.toggleLike(t),
                ),
                _capsuleIcon(
                  icon: Icons.chat_bubble_outline_rounded,
                  color: kNothingTextPrimary,
                  onTap: () => _openComments(context),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: NothingGlass(
            blur: 18,
            radius: 22,
            tint: Colors.black,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: <Widget>[
                _capsuleIcon(
                  icon: Icons.lyrics_outlined,
                  color: kNothingTextPrimary,
                  onTap: () => _openLyrics(context, t),
                ),
                _capsuleIcon(
                  icon: Icons.playlist_add_check_rounded,
                  color: kNothingTextPrimary,
                  onTap: () => _openAdd(context, t),
                ),
                _capsuleIcon(
                  icon: Icons.queue_music_rounded,
                  color: kNothingTextPrimary,
                  onTap: () => _openQueue(context),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _ctrlBtn({
    required IconData icon,
    required bool active,
    required VoidCallback onTap,
    double size = 24,
  }) {
    return BouncyTap(
      onTap: onTap,
      scale: 0.85,
      child: Icon(icon,
          color: active ? kNothingRed : kNothingTextPrimary, size: size),
    );
  }

  Widget _capsuleIcon({
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return BouncyTap(
      onTap: onTap,
      scale: 0.85,
      child: SizedBox(
        width: 44,
        height: 44,
        child: Icon(icon, color: color, size: 22),
      ),
    );
  }
}

// ────────────────────────── Вспомогательные шторки плеера ──────────────────────────
class _LyricsSheet extends StatelessWidget {
  final Track track;
  const _LyricsSheet({required this.track});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: kNothingBg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints:
              BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Expanded(
                    child: Text('Текст песни',
                        style: TextStyle(
                            color: kNothingTextPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w900)),
                  ),
                  BouncyTap(
                    onTap: () => Navigator.of(context).pop(),
                    scale: 0.9,
                    child: const Icon(Icons.close_rounded,
                        color: kNothingTextSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text('${track.artist} — ${track.title}',
                  style: const TextStyle(
                      color: kNothingTextMuted, fontSize: 12)),
              const SizedBox(height: 16),
              Flexible(
                child: SingleChildScrollView(
                  child: Text(
                    '♪ Текст этой песни пока не найден в открытых источниках.\n\n'
                    'Мы автоматически подтягиваем тексты, как только они появляются '
                    'в базе — для «${track.title}» данных ещё нет, но трек уже играет '
                    'в полном качестве.\n\n'
                    'Попробуйте позже: база текстов обновляется ежедневно.',
                    style: const TextStyle(
                        color: kNothingTextSecondary,
                        fontSize: 14,
                        height: 1.5),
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

class _QueueSheet extends StatelessWidget {
  final AppEngine engine;
  const _QueueSheet({required this.engine});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: engine,
      builder: (BuildContext ctx, Widget? _) {
        return Container(
          decoration: const BoxDecoration(
            color: kNothingBg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.75),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text('Очередь треков',
                              style: TextStyle(
                                  color: kNothingTextPrimary,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900)),
                        ),
                      ],
                    ),
                  ),
                  if (engine.currentQueue.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('Очередь пуста',
                          style: TextStyle(color: kNothingTextSecondary)),
                    )
                  else
                    Flexible(
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: engine.currentQueue.length,
                        padding: const EdgeInsets.only(bottom: 12),
                        itemBuilder: (BuildContext ctx, int i) {
                          final Track t = engine.currentQueue[i];
                          return NothingTrackRow(
                            track: t,
                            number: i + 1,
                            isPlaying: engine.current?.id == t.id,
                            isLiked: engine.isLiked(t),
                            onTap: () {
                              engine.playTrack(t,
                                  queue: engine.currentQueue,
                                  from: engine.playingFrom);
                            },
                            onLike: () => engine.toggleLike(t),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CommentsSheet extends StatefulWidget {
  final AppEngine engine;
  const _CommentsSheet({required this.engine});

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _send() {
    final String v = _ctrl.text.trim();
    if (v.isEmpty) return;
    widget.engine.sendMessage(v, attach: widget.engine.current);
    _ctrl.clear();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final Track? t = widget.engine.current;
    return AnimatedBuilder(
      animation: widget.engine,
      builder: (BuildContext ctx, Widget? _) {
        return Container(
          decoration: const BoxDecoration(
            color: kNothingBg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.75),
              child: Padding(
                padding: EdgeInsets.only(
                    bottom: MediaQuery.of(context).viewInsets.bottom),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                      child: Row(
                        children: <Widget>[
                          const Expanded(
                            child: Text('Комментарии',
                                style: TextStyle(
                                    color: kNothingTextPrimary,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900)),
                          ),
                          BouncyTap(
                            onTap: () => Navigator.of(context).pop(),
                            scale: 0.9,
                            child: const Icon(Icons.close_rounded,
                                color: kNothingTextSecondary),
                          ),
                        ],
                      ),
                    ),
                    if (t != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Text('к треку «${t.title}»',
                            style: const TextStyle(
                                color: kNothingTextMuted, fontSize: 12)),
                      ),
                    const SizedBox(height: 8),
                    Flexible(
                      child: widget.engine.chat.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(24),
                              child: Text(
                                'Комментариев пока нет. Напишите первым!',
                                style: TextStyle(
                                    color: kNothingTextSecondary),
                              ),
                            )
                          : ListView.builder(
                              shrinkWrap: true,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              itemCount: widget.engine.chat.length,
                              itemBuilder: (BuildContext ctx, int i) {
                                final ChatMessageItem m =
                                    widget.engine.chat[i];
                                return Container(
                                  margin: const EdgeInsets.symmetric(
                                      vertical: 4),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: m.isMe
                                        ? kNothingRed.withValues(alpha: 0.12)
                                        : kNothingCard,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                        color: m.isMe
                                            ? kNothingRed.withValues(alpha: 0.4)
                                            : kNothingBorder),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(m.author,
                                          style: TextStyle(
                                              color: m.isMe
                                                  ? kNothingRed
                                                  : kNothingTextSecondary,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800)),
                                      const SizedBox(height: 4),
                                      Text(m.text,
                                          style: const TextStyle(
                                              color: kNothingTextPrimary,
                                              fontSize: 13)),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12),
                              decoration: BoxDecoration(
                                color: kNothingCard,
                                borderRadius: BorderRadius.circular(14),
                                border:
                                    Border.all(color: kNothingBorder),
                              ),
                              child: TextField(
                                controller: _ctrl,
                                style: const TextStyle(
                                    color: kNothingTextPrimary,
                                    fontSize: 13),
                                cursorColor: kNothingRed,
                                decoration: const InputDecoration(
                                  hintText: 'Ваш комментарий…',
                                  hintStyle: TextStyle(
                                      color: kNothingTextMuted,
                                      fontSize: 13),
                                  border: InputBorder.none,
                                ),
                                onSubmitted: (_) => _send(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          BouncyTap(
                            onTap: _send,
                            scale: 0.9,
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: const BoxDecoration(
                                color: kNothingRed,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.send_rounded,
                                  color: Colors.white, size: 20),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AddToPlaylistSheet extends StatefulWidget {
  final AppEngine engine;
  final Track track;
  const _AddToPlaylistSheet({required this.engine, required this.track});

  @override
  State<_AddToPlaylistSheet> createState() => _AddToPlaylistSheetState();
}

class _AddToPlaylistSheetState extends State<_AddToPlaylistSheet> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _createAndAdd() {
    final String v = _ctrl.text.trim();
    if (v.isEmpty) return;
    final PlaylistItem p = widget.engine.createPlaylist(v);
    widget.engine.addTrackToPlaylist(p, widget.track);
    _ctrl.clear();
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: kNothingCard,
        content: Text('Добавлено в «${p.name}»',
            style: const TextStyle(color: kNothingTextPrimary)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.engine,
      builder: (BuildContext ctx, Widget? _) {
        return Container(
          decoration: const BoxDecoration(
            color: kNothingBg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.7),
              child: Padding(
                padding: EdgeInsets.only(
                    bottom: MediaQuery.of(context).viewInsets.bottom),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                      child: Row(
                        children: <Widget>[
                          const Expanded(
                            child: Text('Добавить в плейлист',
                                style: TextStyle(
                                    color: kNothingTextPrimary,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900)),
                          ),
                          BouncyTap(
                            onTap: () => Navigator.of(context).pop(),
                            scale: 0.9,
                            child: const Icon(Icons.close_rounded,
                                color: kNothingTextSecondary),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Text('«${widget.track.title}»',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: kNothingTextMuted, fontSize: 12)),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Container(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: kNothingCard,
                                borderRadius: BorderRadius.circular(14),
                                border:
                                    Border.all(color: kNothingBorder),
                              ),
                              child: TextField(
                                controller: _ctrl,
                                style: const TextStyle(
                                    color: kNothingTextPrimary,
                                    fontSize: 13),
                                cursorColor: kNothingRed,
                                decoration: const InputDecoration(
                                  hintText: 'Новый плейлист…',
                                  hintStyle: TextStyle(
                                      color: kNothingTextMuted,
                                      fontSize: 13),
                                  border: InputBorder.none,
                                ),
                                onSubmitted: (_) => _createAndAdd(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          BouncyTap(
                            onTap: _createAndAdd,
                            scale: 0.9,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 12),
                              decoration: BoxDecoration(
                                color: kNothingRed,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Text('Создать',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Flexible(
                      child: widget.engine.playlists.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(24),
                              child: Text('Плейлистов пока нет',
                                  style: TextStyle(
                                      color: kNothingTextSecondary)),
                            )
                          : ListView.builder(
                              shrinkWrap: true,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              itemCount: widget.engine.playlists.length,
                              itemBuilder: (BuildContext ctx, int i) {
                                final PlaylistItem p =
                                    widget.engine.playlists[i];
                                final bool already = p.tracks
                                    .any((Track x) =>
                                        x.id == widget.track.id);
                                return BouncyTap(
                                  onTap: already
                                      ? null
                                      : () {
                                          widget.engine.addTrackToPlaylist(
                                              p, widget.track);
                                          Navigator.of(context).pop();
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              backgroundColor: kNothingCard,
                                              content: Text(
                                                  'Добавлено в «${p.name}»',
                                                  style: const TextStyle(
                                                      color: kNothingTextPrimary)),
                                            ),
                                          );
                                        },
                                  scale: 0.97,
                                  child: Container(
                                    margin: const EdgeInsets.symmetric(
                                        vertical: 4),
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: kNothingCard,
                                      borderRadius:
                                          BorderRadius.circular(14),
                                      border: Border.all(
                                          color: already
                                              ? kNothingRed.withValues(
                                                  alpha: 0.4)
                                              : kNothingBorder),
                                    ),
                                    child: Row(
                                      children: <Widget>[
                                        TrackCoverBox(
                                          url: p.collageCover,
                                          size: 40,
                                          radius: 10,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: <Widget>[
                                              Text(p.name,
                                                  maxLines: 1,
                                                  overflow: TextOverflow
                                                      .ellipsis,
                                                  style: const TextStyle(
                                                      color: kNothingTextPrimary,
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w700)),
                                              const SizedBox(height: 2),
                                              Text('${p.count} треков',
                                                  style: const TextStyle(
                                                      color: kNothingTextMuted,
                                                      fontSize: 11)),
                                            ],
                                          ),
                                        ),
                                        Icon(
                                          already
                                              ? Icons.check_circle_rounded
                                              : Icons.add_circle_outline_rounded,
                                          color: already
                                              ? kNothingRed
                                              : kNothingTextSecondary,
                                          size: 22,
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
// === КОНЕЦ lib/player_and_filters.dart ===
