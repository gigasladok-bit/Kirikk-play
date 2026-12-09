// === НАЧАЛО lib/widgets.dart ===
import 'dart:math';
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'engine.dart';
import 'models.dart';

// ────────────────────────── NothingGlass ──────────────────────────
// Матовое размытое стекло с тонкой обводкой Nothing OS.
class NothingGlass extends StatelessWidget {
  final Widget child;
  final double blur;
  final double radius;
  final Color? tint;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Border? border;
  final double? width;
  final double? height;

  const NothingGlass({
    super.key,
    required this.child,
    this.blur = 22,
    this.radius = 26,
    this.tint,
    this.padding,
    this.margin,
    this.border,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      margin: margin,
      decoration: BoxDecoration(
        color: (tint ?? kNothingCard).withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(radius),
        border: border ??
            Border.all(color: kNothingBorder, width: 1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Padding(
            padding: padding ?? EdgeInsets.zero,
            child: child,
          ),
        ),
      ),
    );
  }
}

// ────────────────────────── BouncyTap ──────────────────────────
// Пружинящее нажатие: AnimatedScale 1.0 → 0.94 → 1.0.
class BouncyTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final Duration duration;

  const BouncyTap({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = 0.94,
    this.duration = const Duration(milliseconds: 120),
  });

  @override
  State<BouncyTap> createState() => _BouncyTapState();
}

class _BouncyTapState extends State<BouncyTap> {
  bool _down = false;

  void _set(bool v) {
    if (!mounted) return;
    setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapCancel: () => _set(false),
      onTapUp: (_) => _set(false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedScale(
        scale: _down ? widget.scale : 1.0,
        duration: widget.duration,
        curve: Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

// ────────────────────────── TrackCoverBox ──────────────────────────
// Квадратная обложка трека с плейсхолдером и лёгкой тенью.
class TrackCoverBox extends StatelessWidget {
  final String? url;
  final double size;
  final double radius;
  final bool showShadow;
  final Widget? overlay;

  const TrackCoverBox({
    super.key,
    required this.url,
    this.size = 52,
    this.radius = 14,
    this.showShadow = false,
    this.overlay,
  });

  @override
  Widget build(BuildContext context) {
    Widget inner;
    if (url != null && url!.isNotEmpty) {
      inner = CachedNetworkImage(
        imageUrl: url!,
        fit: BoxFit.cover,
        width: size,
        height: size,
        placeholder: (BuildContext c, String? u) => _placeholder(),
        errorWidget: (BuildContext c, String? u, Object e) => _placeholder(),
      );
    } else {
      inner = _placeholder();
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        color: kNothingCardAlt,
        boxShadow: showShadow
            ? <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.55),
                  blurRadius: 26,
                  offset: const Offset(0, 12),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            inner,
            if (overlay != null) Positioned.fill(child: overlay!),
          ],
        ),
      ),
    );
  }

  Widget _placeholder() {
    return Container(
      color: kNothingCardAlt,
      child: Icon(
        Icons.music_note_rounded,
        color: kNothingTextMuted,
        size: size * 0.42,
      ),
    );
  }
}

// ────────────────────────── MatrixBadgeIcon ──────────────────────────
// Матричная буква K в стиле Nothing OS с красной LED-точкой.
class MatrixBadgeIcon extends StatelessWidget {
  final double size;
  final String letter;
  final Color color;
  final Color ledColor;
  final bool showDot;

  const MatrixBadgeIcon({
    super.key,
    this.size = 44,
    this.letter = 'K',
    this.color = kNothingTextPrimary,
    this.ledColor = kNothingRed,
    this.showDot = true,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: <Widget>[
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: kNothingCard,
              borderRadius: BorderRadius.circular(size * 0.28),
              border: Border.all(color: kNothingBorder, width: 1),
            ),
            child: Center(
              child: Text(
                letter,
                style: TextStyle(
                  color: color,
                  fontSize: size * 0.55,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -1.2,
                  height: 1.0,
                ),
              ),
            ),
          ),
          if (showDot)
            Positioned(
              right: size * 0.08,
              top: size * 0.08,
              child: Container(
                width: size * 0.18,
                height: size * 0.18,
                decoration: BoxDecoration(
                  color: ledColor,
                  shape: BoxShape.circle,
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: ledColor.withValues(alpha: 0.65),
                      blurRadius: size * 0.16,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
// === ПРОДОЛЖЕНИЕ lib/widgets.dart (Часть Б) ===

// ────────────────────────── LiveEqualizerDots ──────────────────────────
// 3-полосный живой эквалайзер (Nothing-style LED).
class LiveEqualizerDots extends StatefulWidget {
  final bool playing;
  final Color color;
  final double barWidth;
  final double maxHeight;

  const LiveEqualizerDots({
    super.key,
    this.playing = true,
    this.color = kNothingRed,
    this.barWidth = 3,
    this.maxHeight = 14,
  });

  @override
  State<LiveEqualizerDots> createState() => _LiveEqualizerDotsState();
}

class _LiveEqualizerDotsState extends State<LiveEqualizerDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (widget.playing) _c.repeat();
  }

  @override
  void didUpdateWidget(covariant LiveEqualizerDots oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.playing && !_c.isAnimating) {
      _c.repeat();
    } else if (!widget.playing && _c.isAnimating) {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _h(int i, double t) {
    final double phase = t * 2 * 3.14159 + i * 1.7;
    final double v = (0.35 + 0.65 * ((sin(phase) + 1) / 2)).clamp(0.2, 1.0);
    return widget.maxHeight * v;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.barWidth * 3 + 6,
      height: widget.maxHeight,
      child: AnimatedBuilder(
        animation: _c,
        builder: (BuildContext _, Widget? __) {
          final double t = _c.value;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List<Widget>.generate(3, (int i) {
              final double h = widget.playing ? _h(i, t) : widget.maxHeight * 0.25;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 80),
                width: widget.barWidth,
                height: h,
                decoration: BoxDecoration(
                  color: widget.color,
                  borderRadius: BorderRadius.circular(widget.barWidth / 2),
                ),
              );
            }),
          );
        },
      ),
    );
  }
}

// ────────────────────────── KIslandPill ──────────────────────────
// Верхний встроенный островок K-Island в стиле Nothing OS.
class KIslandPill extends StatelessWidget {
  final Track? track;
  final bool isPlaying;
  final VoidCallback? onTap;
  final double height;

  const KIslandPill({
    super.key,
    this.track,
    this.isPlaying = false,
    this.onTap,
    this.height = 38,
  });

  @override
  Widget build(BuildContext context) {
    final Track? t = track;
    return BouncyTap(
      onTap: onTap,
      scale: 0.97,
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(height / 2),
          border: Border.all(color: kNothingBorder, width: 1),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.6),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: kNothingRed,
                shape: BoxShape.circle,
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: kNothingRed.withValues(alpha: 0.7),
                    blurRadius: 8,
                    spreadRadius: 1,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (t != null) ...<Widget>[
              TrackCoverBox(url: t.coverUrl, size: 24, radius: 8),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 150),
                child: Text(
                  t.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: kNothingTextPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ] else ...<Widget>[
              const Text(
                'K-SOUND',
                style: TextStyle(
                  color: kNothingTextPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(width: 10),
            ],
            LiveEqualizerDots(
              playing: isPlaying && t != null,
              color: kNothingRed,
              barWidth: 2.4,
              maxHeight: 12,
            ),
          ],
        ),
      ),
    );
  }
}

// ────────────────────────── MarqueeLine ──────────────────────────
// Бегущая строка (для названия трека и артиста).
class MarqueeLine extends StatefulWidget {
  final String text;
  final TextStyle? style;
  final double velocity;
  final double gap;
  final bool active;

  const MarqueeLine({
    super.key,
    required this.text,
    this.style,
    this.velocity = 32,
    this.gap = 48,
    this.active = true,
  });

  @override
  State<MarqueeLine> createState() => _MarqueeLineState();
}

class _MarqueeLineState extends State<MarqueeLine>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(seconds: 8))
      ..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TextStyle st = widget.style ??
        const TextStyle(
          color: kNothingTextPrimary,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double max = constraints.maxWidth;
        return ClipRect(
          child: AnimatedBuilder(
            animation: _c,
            builder: (BuildContext _, Widget? __) {
              final double totalShift = max + widget.gap;
              final double dx = -(_c.value * totalShift);
              return Stack(
                clipBehavior: Clip.hardEdge,
                children: <Widget>[
                  Transform.translate(
                    offset: Offset(dx, 0),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(widget.text, style: st, softWrap: false),
                        SizedBox(width: widget.gap),
                        Text(widget.text, style: st, softWrap: false),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

// ────────────────────────── NothingTrackRow ──────────────────────────
// Строка трека: обложка, название, артист, бейджи, лайк, меню.
class NothingTrackRow extends StatelessWidget {
  final Track track;
  final int? number;
  final bool isPlaying;
  final bool isLiked;
  final VoidCallback? onTap;
  final VoidCallback? onLike;
  final VoidCallback? onMore;
  final VoidCallback? onDownload;

  const NothingTrackRow({
    super.key,
    required this.track,
    this.number,
    this.isPlaying = false,
    this.isLiked = false,
    this.onTap,
    this.onLike,
    this.onMore,
    this.onDownload,
  });

  @override
  Widget build(BuildContext context) {
    return BouncyTap(
      onTap: onTap,
      scale: 0.98,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isPlaying
              ? kNothingRed.withValues(alpha: 0.10)
              : kNothingCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isPlaying ? kNothingRed.withValues(alpha: 0.4) : kNothingBorder,
            width: 1,
          ),
        ),
        child: Row(
          children: <Widget>[
            if (number != null)
              SizedBox(
                width: 26,
                child: Text(
                  '$number',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: isPlaying ? kNothingRed : kNothingTextMuted,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            TrackCoverBox(
              url: track.coverUrl,
              size: 46,
              radius: 12,
              overlay: isPlaying
                  ? Container(
                      color: Colors.black.withValues(alpha: 0.35),
                      child: const Center(
                        child: Icon(
                          Icons.graphic_eq_rounded,
                          color: kNothingRed,
                          size: 20,
                        ),
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isPlaying
                                ? kNothingRed
                                : kNothingTextPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (track.isOrig) ...<Widget>[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: kNothingRed.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(
                              color: kNothingRed.withValues(alpha: 0.6),
                              width: 0.8,
                            ),
                          ),
                          child: const Text(
                            'ORIG',
                            style: TextStyle(
                              color: kNothingRed,
                              fontSize: 8,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ],
                      if (track.isDownloaded) ...<Widget>[
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.offline_pin_rounded,
                          color: kNothingTextSecondary,
                          size: 14,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    track.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: kNothingTextSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            BouncyTap(
              onTap: onLike,
              scale: 0.85,
              child: Icon(
                isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                color: isLiked ? kNothingRed : kNothingTextMuted,
                size: 20,
              ),
            ),
            const SizedBox(width: 8),
            BouncyTap(
              onTap: onDownload,
              scale: 0.85,
              child: Icon(
                track.isDownloaded
                    ? Icons.download_done_rounded
                    : Icons.download_rounded,
                color: track.isDownloaded
                    ? kNothingRed
                    : kNothingTextMuted,
                size: 20,
              ),
            ),
            const SizedBox(width: 4),
            BouncyTap(
              onTap: onMore,
              scale: 0.85,
              child: const Icon(
                Icons.more_vert_rounded,
                color: kNothingTextMuted,
                size: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
// === КОНЕЦ lib/widgets.dart ===
