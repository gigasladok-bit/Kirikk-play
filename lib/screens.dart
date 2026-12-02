import 'main.dart';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:webview_flutter/webview_flutter.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _ctrl = TextEditingController();
  List<Track> _results = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    AudioService.instance.addListener(_onAudioUpdate);
  }

  void _onAudioUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    AudioService.instance.removeListener(_onAudioUpdate);
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _doSearch([String? preset]) async {
    final q = (preset ?? _ctrl.text).trim();
    if (q.isEmpty) return;
    if (preset != null) _ctrl.text = preset;
    FocusScope.of(context).unfocus();

    setState(() => _loading = true);
    await PrefsService.addHistory(q);
    try {
      final list = await ProxyMusicService.search(q);
      if (mounted) setState(() => _results = list);
    } catch (e) {
      showAppSnack(e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = AudioService.instance;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _ctrl,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _doSearch(),
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Трек, исполнитель или альбом...',
              hintStyle: const TextStyle(color: Colors.white54),
              filled: true,
              fillColor: kCard,
              prefixIcon: const Icon(Icons.search_rounded, color: kAccent),
              suffixIcon: _ctrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white54),
                      onPressed: () {
                        _ctrl.clear();
                        setState(() => _results = []);
                      },
                    )
                  : IconButton(
                      icon: const Icon(Icons.arrow_forward_rounded, color: kAccent),
                      onPressed: () => _doSearch(),
                    ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        if (_results.isEmpty && !_loading && PrefsService.searchHistory.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: PrefsService.searchHistory
                    .map(
                      (h) => ActionChip(
                        backgroundColor: kCard,
                        label: Text(h, style: const TextStyle(color: Colors.white70)),
                        onPressed: () => _doSearch(h),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
        if (_loading)
          const Expanded(
            child: Center(child: CircularProgressIndicator(color: kAccent)),
          )
        else if (_results.isEmpty)
          const Expanded(
            child: Center(
              child: Text(
                'Введите название трека для поиска без VPN',
                style: TextStyle(color: Colors.white54),
              ),
            ),
          )
        else
          Expanded(
            child: ListView.builder(
              itemCount: _results.length,
              itemBuilder: (ctx, i) {
                final t = _results[i];
                final isCached = a.cachedTracks.any((c) => c.id == t.id);
                final isDownloading = a.downloading.contains(t.id);
                final isPlaying = a.current?.id == t.id;

                return ListTile(
                  onTap: () => a.playQueue(_results, i),
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: CachedNetworkImage(
                      imageUrl: t.thumbnail,
                      width: 50,
                      height: 50,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(
                        width: 50,
                        height: 50,
                        color: kCard,
                        child: const Icon(Icons.music_note, color: kAccent),
                      ),
                      errorWidget: (_, __, ___) => Container(
                        width: 50,
                        height: 50,
                        color: kCard,
                        child: const Icon(Icons.music_note, color: kAccent),
                      ),
                    ),
                  ),
                  title: Text(
                    t.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: isPlaying ? kAccent : Colors.white,
                    ),
                  ),
                  subtitle: Text(
                    t.author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: Icon(
                          PrefsService.isLiked(t)
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: PrefsService.isLiked(t) ? kAccentOrange : Colors.white54,
                        ),
                        onPressed: () async {
                          await PrefsService.toggleLike(t);
                          setState(() {});
                        },
                      ),
                      if (isDownloading)
                        const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2, color: kAccent),
                        )
                      else
                        IconButton(
                          icon: Icon(
                            isCached
                                ? Icons.download_done_rounded
                                : Icons.download_rounded,
                            color: isCached ? kAccent : Colors.white70,
                          ),
                          onPressed: isCached ? null : () => a.downloadTrack(t),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class CacheScreen extends StatefulWidget {
  const CacheScreen({super.key});
  @override
  State<CacheScreen> createState() => _CacheScreenState();
}

class _CacheScreenState extends State<CacheScreen> {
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

  Future<void> _importLocalFile() async {
    try {
      final res = await FilePicker.platform.pickFiles(type: FileType.audio);
      if (res == null || res.files.isEmpty) return;
      final file = res.files.first;
      if (file.path == null) return;

      final track = Track(
        id: 'local_${DateTime.now().millisecondsSinceEpoch}',
        title: file.name.replaceAll(RegExp(r'\.(mp3|m4a|wav|ogg|flac)$', caseSensitive: false), ''),
        author: 'Локальный файл',
        localPath: file.path!,
      );
      final a = AudioService.instance;
      a.cachedTracks.insert(0, track);
      await CacheService.save(a.cachedTracks);
      setState(() {});
      showAppSnack('Файл добавлен в офлайн-библиотеку', isError: false);
    } catch (e) {
      showAppSnack('Не удалось импортировать файл: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = AudioService.instance;
    final list = a.cachedTracks;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Офлайн-кэш',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kCard,
                  foregroundColor: kAccent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _importLocalFile,
                icon: const Icon(Icons.folder_open_rounded, size: 18),
                label: const Text('Импорт'),
