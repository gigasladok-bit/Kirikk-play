class PlayerSheet extends StatefulWidget {
  const PlayerSheet({super.key});
  @override
  State<PlayerSheet> createState() => _PlayerSheetState();
}

class _PlayerSheetState extends State<PlayerSheet> {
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

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final a = AudioService.instance;
    final t = a.current;
    if (t == null) {
      return const SizedBox(
        height: 200,
        child: Center(child: Text('Нет активного трека')),
      );
    }

    final pos = a.player.position;
    final dur = a.player.duration ?? Duration.zero;
    final maxMs = dur.inMilliseconds > 0 ? dur.inMilliseconds.toDouble() : 1.0;
    final valMs = pos.inMilliseconds.clamp(0, maxMs.toInt()).toDouble();
    final isCached = a.cachedTracks.any((c) => c.id == t.id);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 24),
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: CachedNetworkImage(
                imageUrl: t.thumbnail,
                width: 240,
                height: 240,
                fit: BoxFit.cover,
                placeholder: (_, __) => Container(
                  width: 240,
                  height: 240,
                  color: kCard,
                  child: const Icon(Icons.music_note_rounded, color: kAccent, size: 72),
                ),
                errorWidget: (_, __, ___) => Container(
                  width: 240,
                  height: 240,
                  color: kCard,
                  child: const Icon(Icons.music_note_rounded, color: kAccent, size: 72),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              t.title,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            Text(
              t.author,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: kAccent, fontSize: 15),
            ),
            const SizedBox(height: 16),
            Slider(
              activeColor: kAccent,
              inactiveColor: Colors.white24,
              value: valMs,
              max: maxMs,
              onChanged: (v) => a.player.seek(Duration(milliseconds: v.toInt())),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(_fmt(pos), style: const TextStyle(color: Colors.white60, fontSize: 12)),
                  Text(_fmt(dur), style: const TextStyle(color: Colors.white60, fontSize: 12)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  icon: Icon(
                    Icons.shuffle_rounded,
                    color: a.isShuffle ? kAccent : Colors.white54,
                  ),
                  onPressed: () {
                    a.isShuffle = !a.isShuffle;
                    setState(() {});
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.skip_previous_rounded, size: 38),
                  onPressed: a.prev,
                ),
                CircleAvatar(
                  radius: 32,
                  backgroundColor: kAccent,
                  child: a.isLoadingStream
                      ? const CircularProgressIndicator(color: Colors.black)
                      : IconButton(
                          icon: Icon(
                            a.player.playing
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            color: Colors.black,
                            size: 38,
                          ),
                          onPressed: a.toggle,
                        ),
                ),
                IconButton(
                  icon: const Icon(Icons.skip_next_rounded, size: 38),
                  onPressed: a.next,
                ),
                IconButton(
                  icon: Icon(
                    isCached ? Icons.download_done_rounded : Icons.download_rounded,
                    color: isCached ? kAccent : Colors.white70,
                  ),
                  onPressed: isCached ? null : () => a.downloadTrack(t),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
// END OF FILE
