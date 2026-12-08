// === НАЧАЛО WIDGETS.DART ===
import 'dart:ui';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'engine.dart';
import 'models.dart' show Track;
const Color kNothingCard = Color(0xFF151518);
const Color kNothingCardAlt = Color(0xFF1E1E22);
const Color kNothingRed = Color(0xFFD71921);
const Color kNothingBorder = Color(0x1FFFFFFF);

class NothingGlass extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final Color? tint;
  final Border? border;

  const NothingGlass({
    super.key,
    required this.child,
    this.borderRadius = 26,
    this.padding,
    this.tint,
    this.border,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: tint ?? const Color(0xCC161619),
            borderRadius: BorderRadius.circular(borderRadius),
            border: border ?? Border.all(color: kNothingBorder, width: 1),
          ),
          child: child,
        ),
      ),
    );
  }
}

class BouncyTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;

  const BouncyTap({super.key, required this.child, this.onTap});

  @override
  State<BouncyTap> createState() => _BouncyTapState();
}

class _BouncyTapState extends State<BouncyTap> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap?.call();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

class TrackCoverBox extends StatelessWidget {
  final String url;
  final double size;
  final double radius;
  final Color glowColor;

  const TrackCoverBox({
    super.key,
    required this.url,
    this.size = 52,
    this.radius = 14,
    this.glowColor = kNothingRed,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: kNothingCardAlt,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [glowColor.withValues(alpha: 0.55), const Color(0xFF141417)],
          ),
        ),
        child: url.startsWith('http')
            ? CachedNetworkImage(
                imageUrl: url,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => _matrixPlaceholder(),
              )
            : _matrixPlaceholder(),
      ),
    );
  }

  Widget _matrixPlaceholder() {
    return Center(
      child: Icon(
        Icons.graphic_eq_rounded,
        color: Colors.white.withValues(alpha: 0.78),
        size: size * 0.44,
      ),
    );
  }
}

class MatrixBadgeIcon extends StatelessWidget {
  final IconData icon;
  final Color bg;
  final Color iconColor;

  const MatrixBadgeIcon({
    super.key,
    required this.icon,
    this.bg = kNothingRed,
    this.iconColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(icon, color: iconColor, size: 22),
          Positioned(
            top: 5,
            right: 5,
            child: Container(
              width: 4,
              height: 4,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.8),
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class LiveEqualizerDots extends StatefulWidget {
  final bool active;
  final Color color;

  const LiveEqualizerDots({
    super.key,
    required this.active,
    this.color = kNothingRed,
  });

  @override
  State<LiveEqualizerDots> createState() => _LiveEqualizerDotsState();
}

class _LiveEqualizerDotsState extends State<LiveEqualizerDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        final v = widget.active ? _ctrl.value : 0.2;
        final heights = [8 + v * 10, 16 - v * 9, 10 + v * 8];
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: List.generate(3, (i) {
            return Container(
              width: 3,
              height: heights[i],
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(
                color: widget.color,
                borderRadius: BorderRadius.circular(2),
              ),
            );
          }),
        );
      },
    );
  }
}

class KIslandPill extends StatelessWidget {
  final VoidCallback onTap;

  const KIslandPill({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final engine = AppEngine.instance;
    final t = engine.currentTrack;

    return BouncyTap(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF050506),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: engine.isPlaying
                ? kNothingRed.withValues(alpha: 0.65)
                : Colors.white.withValues(alpha: 0.14),
          ),
          boxShadow: [
            if (engine.isPlaying)
              BoxShadow(
                color: kNothingRed.withValues(alpha: 0.22),
                blurRadius: 14,
                spreadRadius: 1,
              ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: engine.isPlaying ? kNothingRed : Colors.white38,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            TrackCoverBox(url: t.coverUrl, size: 22, radius: 7, glowColor: t.glowColor),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 125),
              child: Text(
                t.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                ),
              ),
            ),
            const SizedBox(width: 8),
            LiveEqualizerDots(active: engine.isPlaying),
          ],
        ),
      ),
    );
  }
}

class MarqueeLine extends StatefulWidget {
  final String text;
  final TextStyle style;

  const MarqueeLine({super.key, required this.text, required this.style});

  @override
  State<MarqueeLine> createState() => _MarqueeLineState();
}

class _MarqueeLineState extends State<MarqueeLine> {
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loop());
  }

  Future<void> _loop() async {
    while (mounted) {
      await Future.delayed(const Duration(seconds: 2));
      if (!mounted || !_scroll.hasClients) break;
      final max = _scroll.position.maxScrollExtent;
      if (max > 4) {
        await _scroll.animateTo(
          max,
          duration: Duration(milliseconds: (max * 28).toInt().clamp(1500, 6000)),
          curve: Curves.linear,
        );
        await Future.delayed(const Duration(seconds: 1));
        if (!mounted || !_scroll.hasClients) break;
        await _scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOut,
        );
      }
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      child: Text(widget.text, style: widget.style, maxLines: 1),
    );
  }
}

class NothingTrackRow extends StatelessWidget {
  final Track track;
  final int? indexNumber;
  final VoidCallback onTap;
  final VoidCallback? onArtistTap;

  const NothingTrackRow({
    super.key,
    required this.track,
    this.indexNumber,
    required this.onTap,
    this.onArtistTap,
  });

  @override
  Widget build(BuildContext context) {
    final engine = AppEngine.instance;
    final active = engine.currentTrack.title == track.title &&
        engine.currentTrack.author == track.author;
    final downloaded = engine.isDownloaded(track);

    return BouncyTap(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF1D1819) : kNothingCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active ? kNothingRed.withValues(alpha: 0.55) : kNothingBorder,
          ),
        ),
        child: Row(
          children: [
            if (indexNumber != null)
              SizedBox(
                width: 24,
                child: Text(
                  '$indexNumber',
                  style: TextStyle(
                    color: active ? kNothingRed : Colors.white54,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            TrackCoverBox(
              url: track.coverUrl,
              size: 48,
              radius: 14,
              glowColor: track.glowColor,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: active ? kNothingRed : Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      if (track.isUncensoredOrig) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.white12),
                          ),
                          child: const Text(
                            'ORIG',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  GestureDetector(
                    onTap: onArtistTap,
                    child: Text(
                      track.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white54, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
            if (active && engine.isPlaying)
              const Padding(
                padding: EdgeInsets.only(right: 8),
                child: LiveEqualizerDots(active: true),
              ),
            IconButton(
              icon: Icon(
                downloaded ? Icons.download_done_rounded : Icons.arrow_downward_rounded,
                color: downloaded ? kNothingRed : Colors.white60,
                size: 20,
              ),
              onPressed: () => engine.downloadTrack(track),
            ),
          ],
        ),
      ),
    );
  }
}
// === КОНЕЦ WIDGETS.DART ===
