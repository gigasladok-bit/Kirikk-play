// === НАЧАЛО lib/library_profile_artist.dart ===
import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'engine.dart';
import 'models.dart';
import 'widgets.dart';

// ────────────────────────── Экран 4: Медиатека ──────────────────────────
class LibraryScreen extends StatefulWidget {
  final AppEngine engine;
  final void Function(Track track, List<Track> queue, String from) onPlay;
  final void Function(PlaylistItem p)? onOpenPlaylist;
  final VoidCallback? onOpenVkImport;

  const LibraryScreen({
    super.key,
    required this.engine,
    required this.onPlay,
    this.onOpenPlaylist,
    this.onOpenVkImport,
  });

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  AppEngine get e => widget.engine;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: NothingPresets.libraryTabs.length, vsync: this);
    _tab.addListener(() {
      if (!_tab.indexIsChanging) setState(() {});
    });
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  Future<void> _pickLocalFile() async {
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        allowMultiple: true,
      );
      if (result == null || result.files.isEmpty) return;
      for (final PlatformFile f in result.files) {
        if (f.path == null) continue;
        await e.importLocalFile(f.path!, f.name);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: kNothingCard,
          content: Text(
            'Добавлено файлов: ${result.files.length}',
            style: const TextStyle(color: kNothingTextPrimary),
          ),
        ),
      );
    } catch (_) {}
  }

  void _openVkImport() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.8),
      builder: (BuildContext ctx) => VkDualImportSheet(engine: e),
    );
  }

  List<PlaylistItem> get _downloadedPlaylists {
    return e.playlists
        .where((PlaylistItem p) =>
            p.name == 'Скачанное' || p.name == 'С телефона')
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: e,
      builder: (BuildContext ctx, Widget? _) {
        return Column(
          children: <Widget>[
            _header(),
            _vkBanner(),
            _quickRows(),
            _tabBar(),
            Expanded(
              child: IndexedStack(
                index: _tab.index,
                children: <Widget>[
                  _playlistsTab(),
                  _downloadedTab(),
                  _historyTab(),
                ],
              ),
            ),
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
          const Text(
            'МЕДИАТЕКА',
            style: TextStyle(
              color: kNothingTextPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _vkBanner() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: BouncyTap(
        onTap: _openVkImport,
        scale: 0.97,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: kNothingCard,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: kNothingRed.withValues(alpha: 0.5)),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: kNothingRed.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.cloud_download_rounded,
                    color: kNothingRed, size: 24),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Перенеси свою музыку',
                      style: TextStyle(
                        color: kNothingTextPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Импорт из ВК без цензуры',
                      style: TextStyle(
                        color: kNothingTextMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded,
                  color: kNothingRed, size: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _quickRows() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: Column(
        children: <Widget>[
          _quickRow(
            icon: Icons.download_done_rounded,
            title: 'Скачанное',
            subtitle: '${_downloadedPlaylists.fold<int>(0, (int s, PlaylistItem p) => s + p.count)} треков',
            onTap: () {
              _tab.index = 1;
              setState(() {});
            },
          ),
          const SizedBox(height: 8),
          _quickRow(
            icon: Icons.folder_open_rounded,
            title: 'С телефона',
            subtitle: 'Выбрать аудиофайлы',
            onTap: _pickLocalFile,
          ),
          const SizedBox(height: 8),
          _quickRow(
            icon: Icons.history_rounded,
            title: 'История',
            subtitle: '${e.history.length} прослушано',
            onTap: () {
              _tab.index = 2;
              setState(() {});
            },
          ),
        ],
      ),
    );
  }

  Widget _quickRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return BouncyTap(
      onTap: onTap,
      scale: 0.97,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: kNothingCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: kNothingBorder),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: kNothingCardAlt,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: kNothingTextPrimary, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: const TextStyle(
                      color: kNothingTextPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: kNothingTextMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded,
                color: kNothingTextMuted, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _tabBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: kNothingCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: kNothingBorder),
        ),
        child: TabBar(
          controller: _tab,
          indicator: BoxDecoration(
            color: kNothingRed.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(12),
          ),
          indicatorSize: TabBarIndicatorSize.tab,
          indicatorPadding: const EdgeInsets.all(3),
          dividerColor: Colors.transparent,
          labelColor: kNothingRed,
          unselectedLabelColor: kNothingTextSecondary,
          labelStyle: const TextStyle(
              fontSize: 12, fontWeight: FontWeight.w900),
          unselectedLabelStyle: const TextStyle(
              fontSize: 12, fontWeight: FontWeight.w600),
          tabs: NothingPresets.libraryTabs
              .map((String t) => Tab(text: t))
              .toList(),
        ),
      ),
    );
  }

  Widget _playlistsTab() {
    final List<PlaylistItem> all = e.playlists;
    if (all.isEmpty) {
      return _emptyState('Плейлистов пока нет',
          'Создайте плейлист или импортируйте ВК');
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(0, 0, 0, 140),
      itemCount: all.length + 1,
      itemBuilder: (BuildContext ctx, int i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: BouncyTap(
                    onTap: () => _createPlaylistDialog(),
                    scale: 0.96,
                    child: Container(
                      height: 40,
                      decoration: BoxDecoration(
                        color: kNothingRed,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Icon(Icons.add_rounded,
                              color: Colors.white, size: 18),
                          SizedBox(width: 6),
                          Text('Новый плейлист',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        final PlaylistItem p = all[i - 1];
        return _playlistTile(p);
      },
    );
  }

  Future<void> _createPlaylistDialog() async {
    final TextEditingController c = TextEditingController();
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        backgroundColor: kNothingCard,
        title: const Text('Новый плейлист',
            style: TextStyle(color: kNothingTextPrimary)),
        content: TextField(
          controller: c,
          autofocus: true,
          style: const TextStyle(color: kNothingTextPrimary),
          cursorColor: kNothingRed,
          decoration: const InputDecoration(
            hintText: 'Название',
            hintStyle: TextStyle(color: kNothingTextMuted),
            enabledBorder:
                UnderlineInputBorder(borderSide: BorderSide(color: kNothingBorder)),
            focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: kNothingRed)),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена',
                style: TextStyle(color: kNothingTextSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child: const Text('Создать',
                style: TextStyle(color: kNothingRed)),
          ),
        ],
      ),
    );
    c.dispose();
    if (name != null && name.isNotEmpty) {
      e.createPlaylist(name);
    }
  }

  Widget _playlistTile(PlaylistItem p) {
    return BouncyTap(
      onTap: () => widget.onOpenPlaylist?.call(p),
      scale: 0.97,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: kNothingCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: p.isVkImported
                ? kNothingRed.withValues(alpha: 0.4)
                : kNothingBorder,
          ),
        ),
        child: Row(
          children: <Widget>[
            TrackCoverBox(url: p.collageCover, size: 54, radius: 12),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: kNothingTextPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (p.isVkImported) ...<Widget>[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: kNothingRed.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: const Text('VK',
                              style: TextStyle(
                                  color: kNothingRed,
                                  fontSize: 8,
                                  fontWeight: FontWeight.w900)),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text('${p.count} треков',
                      style: const TextStyle(
                          color: kNothingTextMuted, fontSize: 11)),
                ],
              ),
            ),
            BouncyTap(
              onTap: () => e.removePlaylist(p),
              scale: 0.85,
              child: const Icon(Icons.more_vert_rounded,
                  color: kNothingTextMuted, size: 20),
            ),
          ],
        ),
      ),
    );
  }

  Widget _downloadedTab() {
    final List<PlaylistItem> lists = _downloadedPlaylists;
    final List<Track> allTracks = <Track>[];
    for (final PlaylistItem p in lists) {
      allTracks.addAll(p.tracks);
    }
    if (allTracks.isEmpty) {
      return _emptyState('Ничего не скачано',
          'Тапните ⬇ на любом треке, чтобы сохранить его офлайн');
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 140),
      itemCount: allTracks.length,
      itemBuilder: (BuildContext ctx, int i) {
        final Track t = allTracks[i];
        return NothingTrackRow(
          track: t,
          isPlaying: e.current?.id == t.id,
          isLiked: e.isLiked(t),
          onTap: () => widget.onPlay(t, allTracks, 'Скачанное'),
          onLike: () => e.toggleLike(t),
        );
      },
    );
  }

  Widget _historyTab() {
    if (e.history.isEmpty) {
      return _emptyState('История пуста', 'Здесь появятся прослушанные треки');
    }
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
          child: Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'НЕДАВНИЕ',
                  style: TextStyle(
                    color: kNothingTextMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.6,
                  ),
                ),
              ),
              BouncyTap(
                onTap: e.clearHistory,
                scale: 0.9,
                child: const Text(
                  'Очистить',
                  style: TextStyle(
                    color: kNothingRed,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: 140),
            itemCount: e.history.length,
            itemBuilder: (BuildContext ctx, int i) {
              final Track t = e.history[i];
              return NothingTrackRow(
                track: t,
                isPlaying: e.current?.id == t.id,
                isLiked: e.isLiked(t),
                onTap: () => widget.onPlay(t, e.history, 'История'),
                onLike: () => e.toggleLike(t),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _emptyState(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.all(30),
      child: Column(
        children: <Widget>[
          const Icon(Icons.inbox_rounded,
              color: kNothingTextMuted, size: 56),
          const SizedBox(height: 10),
          Text(title,
              style: const TextStyle(
                  color: kNothingTextSecondary,
                  fontSize: 14,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: kNothingTextMuted, fontSize: 12)),
        ],
      ),
    );
  }
}

// ────────────────────────── VkDualImportSheet ──────────────────────────
// Двойной импорт ВК: (1) по ссылке, (2) через WebView "Моя музыка".
class VkDualImportSheet extends StatefulWidget {
  final AppEngine engine;
  const VkDualImportSheet({super.key, required this.engine});

  @override
  State<VkDualImportSheet> createState() => _VkDualImportSheetState();
}

class _VkDualImportSheetState extends State<VkDualImportSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;
  final TextEditingController _linkCtrl = TextEditingController();

  WebViewController? _web;
  final List<Track> _grabbed = <Track>[];
  bool _webLoading = true;

  AppEngine get e => widget.engine;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
    _tab.addListener(() {
      if (_tab.index == 1 && _web == null) _initWebView();
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tab.dispose();
    _linkCtrl.dispose();
    super.dispose();
  }

  void _initWebView() {
    final WebViewController c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(kNothingBg)
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (String url) {
          if (mounted) setState(() => _webLoading = true);
        },
        onPageFinished: (String url) {
          if (mounted) setState(() => _webLoading = false);
          _injectInterceptor();
        },
      ))
      ..loadRequest(Uri.parse('https://m.vk.com/audio'));
    setState(() => _web = c);
  }

  Future<void> _injectInterceptor() async {
    final WebViewController? c = _web;
    if (c == null) return;
    const String js = '''
      (function(){
        if (window.__ksHooked) return;
        window.__ksHooked = true;
        function grab(){
          try {
            var els = document.querySelectorAll('[data-audio]');
            var arr = [];
            els.forEach(function(el){
              var raw = el.getAttribute('data-audio');
              if (!raw) return;
              try {
                var data = JSON.parse(raw);
                if (Array.isArray(data)) {
                  data.forEach(function(it){
                    if (it && it.title) arr.push({p: it.performer||'', t: it.title});
                  });
                }
              } catch(e){}
            });
            if (arr.length && window.KSoundBridge) {
              window.KSoundBridge.postMessage(JSON.stringify(arr));
            }
          } catch(e){}
        }
        setInterval(grab, 1500);
      })();
    ''';
    try {
      await c.runJavaScript(js);
      await c.addJavaScriptChannel(
        'KSoundBridge',
        onMessageReceived: (JavaScriptMessage m) {
          _parseGrabbed(m.message);
        },
      );
    } catch (_) {}
  }

  void _parseGrabbed(String json) {
    try {
      final dynamic raw = json;
      // jsonDecode недоступен без импорта dart:convert, поэтому используем простой парсер:
      // но у нас импорт dart:convert не запрещён? По ТЗ — только конкретные импорты.
      // Обойдёмся регуляркой — безопасно и без импортов.
      final RegExp re = RegExp(r'"p":"([^"]*)","t":"([^"]+)"');
      final List<Track> fresh = <Track>[];
      for (final Match m in re.allMatches(json)) {
        final String perf = m.group(1) ?? '';
        final String title = m.group(2) ?? '';
        if (title.isEmpty) continue;
        if (_grabbed.any((Track x) =>
            x.title == title && x.artist == perf)) continue;
        fresh.add(Track(
          id: 'vkw_${DateTime.now().microsecondsSinceEpoch}_${_grabbed.length}',
          title: MusicCatalogService.cleanCensoredTitle(title),
          artist: perf.isEmpty ? 'ВК' : perf,
          source: 'vk',
        ));
      }
      if (fresh.isNotEmpty && mounted) {
        setState(() {
          _grabbed.addAll(fresh);
        });
      }
    } catch (_) {}
  }

  Future<void> _grabFromWeb() async {
    if (_grabbed.isEmpty) return;
    final List<Track> snapshot = List<Track>.from(_grabbed);
    Navigator.of(context).pop();
    await e.importVkFromList(snapshot, 'ВК (WebView)');
  }

  Future<void> _grabFromLink() async {
    final String link = _linkCtrl.text.trim();
    if (link.isEmpty) return;
    Navigator.of(context).pop();
    await e.importVkLink(link);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: e,
      builder: (BuildContext ctx, Widget? _) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.92,
          decoration: const BoxDecoration(
            color: kNothingBg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              children: <Widget>[
                const SizedBox(height: 10),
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
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: <Widget>[
                      const Expanded(
                        child: Text(
                          'Импорт из ВК',
                          style: TextStyle(
                            color: kNothingTextPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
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
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: kNothingCard,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: kNothingBorder),
                    ),
                    child: TabBar(
                      controller: _tab,
                      indicator: BoxDecoration(
                        color: kNothingRed.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      indicatorSize: TabBarIndicatorSize.tab,
                      indicatorPadding: const EdgeInsets.all(3),
                      dividerColor: Colors.transparent,
                      labelColor: kNothingRed,
                      unselectedLabelColor: kNothingTextSecondary,
                      labelStyle: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w900),
                      unselectedLabelStyle: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600),
                      tabs: const <Widget>[
                        Tab(text: 'По ссылке'),
                        Tab(text: 'WebView'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (e.isImporting) _progressBanner(),
                Expanded(
                  child: IndexedStack(
                    index: _tab.index,
                    children: <Widget>[
                      _linkTab(),
                      _webTab(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _progressBanner() {
    final double v = e.importTotal == 0
        ? 0
        : (e.importDone / e.importTotal).clamp(0.0, 1.0);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kNothingRed.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kNothingRed.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.sync_rounded, color: kNothingRed, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  e.importPhase,
                  style: const TextStyle(
                    color: kNothingRed,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '${(v * 100).round()}%',
                style: const TextStyle(
                    color: kNothingRed,
                    fontSize: 12,
                    fontWeight: FontWeight.w900),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: v,
              minHeight: 4,
              backgroundColor: Colors.white.withValues(alpha: 0.08),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(kNothingRed),
            ),
          ),
        ],
      ),
    );
  }

  Widget _linkTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Text(
            'Ссылка на открытый плейлист ВК',
            style: TextStyle(
              color: kNothingTextSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'vk.com/music/playlist/…  ·  m.vk.com/audio?act=audio_playlist…',
            style: TextStyle(color: kNothingTextMuted, fontSize: 11),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: kNothingCard,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: kNothingBorder),
            ),
            child: TextField(
              controller: _linkCtrl,
              style: const TextStyle(
                  color: kNothingTextPrimary, fontSize: 13),
              cursorColor: kNothingRed,
              decoration: const InputDecoration(
                hintText: 'https://vk.com/music/playlist/…',
                hintStyle: TextStyle(
                    color: kNothingTextMuted, fontSize: 13),
                border: InputBorder.none,
              ),
            ),
          ),
          const SizedBox(height: 14),
          BouncyTap(
            onTap: e.isImporting ? null : _grabFromLink,
            scale: 0.97,
            child: Container(
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: e.isImporting ? kNothingCardAlt : kNothingRed,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                'ИМПОРТИРОВАТЬ',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.4,
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: kNothingCard,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: kNothingBorder),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Что произойдёт',
                    style: TextStyle(
                        color: kNothingTextPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w800)),
                SizedBox(height: 6),
                Text(
                  '• Названия очистятся от «(Clean)», «(Radio Edit)», «*», «(Цензура)»\n'
                  '• Каждый трек в фоне прогонится через поиск оригиналов\n'
                  '• Треки получат бейдж ORIG и прямые ссылки без цензуры\n'
                  '• Прогресс отображается: «Оригиналы X / Y»',
                  style: TextStyle(
                      color: kNothingTextSecondary,
                      fontSize: 11,
                      height: 1.6),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _webTab() {
    if (_web == null) {
      return Center(
        child: BouncyTap(
          onTap: _initWebView,
          scale: 0.94,
          child: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
            decoration: BoxDecoration(
              color: kNothingRed,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Text(
              'Открыть m.vk.com/audio',
              style: TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: <Widget>[
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Stack(
              children: <Widget>[
                WebViewWidget(controller: _web!),
                if (_webLoading)
                  const Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                            kNothingRed),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Захвачено: ${_grabbed.length}',
                  style: TextStyle(
                    color: _grabbed.isEmpty
                        ? kNothingTextMuted
                        : kNothingRed,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              BouncyTap(
                onTap: _grabbed.isEmpty || e.isImporting
                    ? null
                    : _grabFromWeb,
                scale: 0.94,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    color: _grabbed.isEmpty
                        ? kNothingCardAlt
                        : kNothingRed,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    'Забрать (${_grabbed.length})',
                    style: TextStyle(
                      color: _grabbed.isEmpty
                          ? kNothingTextMuted
                          : Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Прокрутите «Мою музыку» — треки подхватываются автоматически',
          style: TextStyle(color: kNothingTextMuted, fontSize: 10),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 10),
      ],
    );
  }
}

// === ПРОДОЛЖЕНИЕ В ЧАСТИ Б (ProfileScreen) ===
// === ПРОДОЛЖЕНИЕ lib/library_profile_artist.dart (Часть Б) ===

// ────────────────────────── Экран 5: Профиль ──────────────────────────
class ProfileScreen extends StatelessWidget {
  final AppEngine engine;
  final void Function(Track track, List<Track> queue, String from) onPlay;
  final void Function(PlaylistItem p)? onOpenPlaylist;

  const ProfileScreen({
    super.key,
    required this.engine,
    required this.onPlay,
    this.onOpenPlaylist,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: engine,
      builder: (BuildContext ctx, Widget? _) {
        return SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 160),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _header(context),
              _avatarCard(context),
              _stats(),
              _actionButtons(context),
              _visitingTrack(context),
              _playlistsStrip(context),
            ],
          ),
        );
      },
    );
  }

  Widget _header(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
      child: Row(
        children: <Widget>[
          const MatrixBadgeIcon(size: 40, letter: 'K'),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'ПРОФИЛЬ',
              style: TextStyle(
                color: kNothingTextPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.6,
              ),
            ),
          ),
          BouncyTap(
            onTap: () => _shareProfile(context),
            scale: 0.9,
            child: Container(
              width: 40,
              height: 40,
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: kNothingCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: kNothingBorder),
              ),
              child: const Icon(Icons.share_rounded,
                  color: kNothingTextSecondary, size: 18),
            ),
          ),
          BouncyTap(
            onTap: () => _showSettings(context),
            scale: 0.9,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: kNothingCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: kNothingBorder),
              ),
              child: const Icon(Icons.settings_outlined,
                  color: kNothingTextSecondary, size: 18),
            ),
          ),
        ],
      ),
    );
  }

  void _shareProfile(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: kNothingCard,
        content: Text(
          'Профиль: ${engine.username}',
          style: const TextStyle(color: kNothingTextPrimary),
        ),
      ),
    );
  }

  void _showSettings(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        return Container(
          decoration: const BoxDecoration(
            color: kNothingBg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text('Настройки',
                          style: TextStyle(
                              color: kNothingTextPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w900)),
                    ),
                    BouncyTap(
                      onTap: () => Navigator.of(ctx).pop(),
                      scale: 0.9,
                      child: const Icon(Icons.close_rounded,
                          color: kNothingTextSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _settingsRow(Icons.cached_rounded, 'Сбросить настройки рекомендаций',
                    () {
                  engine.resetRecSettings();
                  Navigator.of(ctx).pop();
                }),
                _settingsRow(Icons.history_toggle_off_rounded, 'Очистить историю',
                    () {
                  engine.clearHistory();
                  Navigator.of(ctx).pop();
                }),
                _settingsRow(Icons.info_outline_rounded, 'О приложении K-Sound',
                    () {
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      backgroundColor: kNothingCard,
                      content: Text(
                        'K-Sound 1.0.0 · Разработчик KIRIKK',
                        style: TextStyle(color: kNothingTextPrimary),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _settingsRow(IconData icon, String label, VoidCallback onTap) {
    return BouncyTap(
      onTap: onTap,
      scale: 0.97,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: kNothingCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: kNothingBorder),
        ),
        child: Row(
          children: <Widget>[
            Icon(icon, color: kNothingTextSecondary, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label,
                  style: const TextStyle(
                      color: kNothingTextPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700)),
            ),
            const Icon(Icons.chevron_right_rounded,
                color: kNothingTextMuted, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _avatarCard(BuildContext context) {
    final DateTime reg = engine.registered;
    final String dateStr =
        '${reg.day.toString().padLeft(2, '0')}.${reg.month.toString().padLeft(2, '0')}.${reg.year}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Row(
        children: <Widget>[
          Container(
            width: 84,
            height: 84,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: kNothingRed, width: 2),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: kNothingRed.withValues(alpha: 0.3),
                  blurRadius: 18,
                ),
              ],
            ),
            child: Container(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: kNothingCardAlt,
              ),
              child: const Center(
                child: Text(
                  'K',
                  style: TextStyle(
                    color: kNothingTextPrimary,
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  engine.nick,
                  style: const TextStyle(
                    color: kNothingTextPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  engine.username,
                  style: const TextStyle(
                    color: kNothingTextMuted,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'С нами с $dateStr',
                  style: const TextStyle(
                    color: kNothingTextMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stats() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: kNothingCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: kNothingBorder),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: <Widget>[
            _statItem(engine.followers.toString(), 'Подписчики'),
            Container(
              width: 1,
              height: 30,
              color: kNothingBorder,
            ),
            _statItem(engine.following.toString(), 'Подписки'),
            Container(
              width: 1,
              height: 30,
              color: kNothingBorder,
            ),
            _statItem(
              '${engine.guests}',
              'Гости',
              showLock: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _statItem(String count, String label, {bool showLock = false}) {
    return Expanded(
      child: Column(
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(
                count,
                style: const TextStyle(
                  color: kNothingTextPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (showLock) ...<Widget>[
                const SizedBox(width: 4),
                const Icon(Icons.lock_outline_rounded,
                    color: kNothingTextMuted, size: 12),
              ],
            ],
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              color: kNothingTextMuted,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionButtons(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      child: Row(
        children: <Widget>[
          Expanded(
            child: BouncyTap(
              onTap: () => _editProfile(context),
              scale: 0.96,
              child: Container(
                height: 46,
                decoration: BoxDecoration(
                  color: kNothingRed,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(Icons.edit_outlined,
                        color: Colors.white, size: 16),
                    SizedBox(width: 6),
                    Text('Изменить профиль',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: BouncyTap(
              onTap: () => _showAppearance(context),
              scale: 0.96,
              child: Container(
                height: 46,
                decoration: BoxDecoration(
                  color: kNothingCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: kNothingBorder),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(Icons.palette_outlined,
                        color: kNothingTextPrimary, size: 16),
                    SizedBox(width: 6),
                    Text('Оформление',
                        style: TextStyle(
                            color: kNothingTextPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _editProfile(BuildContext context) {
    final TextEditingController nickCtrl =
        TextEditingController(text: engine.nick);
    final TextEditingController userCtrl =
        TextEditingController(text: engine.username);
    showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        backgroundColor: kNothingCard,
        title: const Text('Изменить профиль',
            style: TextStyle(color: kNothingTextPrimary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: nickCtrl,
              style: const TextStyle(color: kNothingTextPrimary),
              cursorColor: kNothingRed,
              decoration: const InputDecoration(
                labelText: 'Никнейм',
                labelStyle: TextStyle(color: kNothingTextMuted),
                enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: kNothingBorder)),
                focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: kNothingRed)),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: userCtrl,
              style: const TextStyle(color: kNothingTextPrimary),
              cursorColor: kNothingRed,
              decoration: const InputDecoration(
                labelText: '@username',
                labelStyle: TextStyle(color: kNothingTextMuted),
                enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: kNothingBorder)),
                focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: kNothingRed)),
              ),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена',
                style: TextStyle(color: kNothingTextSecondary)),
          ),
          TextButton(
            onPressed: () {
              engine.updateProfile(
                newNick: nickCtrl.text.trim(),
                newUsername: userCtrl.text.trim(),
              );
              Navigator.pop(ctx);
            },
            child: const Text('Сохранить',
                style: TextStyle(color: kNothingRed)),
          ),
        ],
      ),
    ).then((_) {
      nickCtrl.dispose();
      userCtrl.dispose();
    });
  }

  void _showAppearance(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) => Container(
        decoration: const BoxDecoration(
          color: kNothingBg,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Expanded(
                    child: Text('Оформление',
                        style: TextStyle(
                            color: kNothingTextPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w900)),
                  ),
                  BouncyTap(
                    onTap: () => Navigator.of(ctx).pop(),
                    scale: 0.9,
                    child: const Icon(Icons.close_rounded,
                        color: kNothingTextSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Тема Nothing OS зафиксирована: глубокий матовый чёрный с фирменным красным.',
                style: TextStyle(
                    color: kNothingTextSecondary,
                    fontSize: 13,
                    height: 1.5),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  _colorDot(kNothingBg, 'Чёрный'),
                  const SizedBox(width: 10),
                  _colorDot(kNothingRed, 'Сигнальный'),
                  const SizedBox(width: 10),
                  _colorDot(kNothingCardAlt, 'Графит'),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _colorDot(Color c, String label) {
    return Column(
      children: <Widget>[
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: c,
            shape: BoxShape.circle,
            border: Border.all(color: kNothingBorder),
          ),
        ),
        const SizedBox(height: 4),
        Text(label,
            style: const TextStyle(
                color: kNothingTextMuted, fontSize: 10)),
      ],
    );
  }

  Widget _visitingTrack(BuildContext context) {
    final Track? v = engine.visitingTrack;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Text(
            'ТРЕК-ВИЗИТКА',
            style: TextStyle(
              color: kNothingTextMuted,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.8,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: kNothingCard,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: kNothingBorder),
            ),
            child: Row(
              children: <Widget>[
                TrackCoverBox(
                  url: v?.coverUrl,
                  size: 54,
                  radius: 12,
                  overlay: v == null
                      ? null
                      : Container(
                          color: Colors.black.withValues(alpha: 0.3),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        v?.title ?? 'Не выбран',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: kNothingTextPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        v?.artist ?? 'Выберите закреплённый трек',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: kNothingTextMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                BouncyTap(
                  onTap: v == null
                      ? null
                      : () => onPlay(v, <Track>[v], 'Трек-визитка'),
                  scale: 0.88,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      color: kNothingRed,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.play_arrow_rounded,
                        color: Colors.white, size: 22),
                  ),
                ),
                const SizedBox(width: 6),
                BouncyTap(
                  onTap: () => _pickVisiting(context),
                  scale: 0.88,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: kNothingCardAlt,
                      shape: BoxShape.circle,
                      border: Border.all(color: kNothingBorder),
                    ),
                    child: const Icon(Icons.swap_horiz_rounded,
                        color: kNothingTextPrimary, size: 20),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _pickVisiting(BuildContext context) {
    final List<Track> pool = <Track>[
      ...engine.liked,
      ...engine.history,
    ];
    if (pool.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: kNothingCard,
          content: Text('Сначала лайкните трек или послушайте что-нибудь',
              style: TextStyle(color: kNothingTextPrimary)),
        ),
      );
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) => Container(
        decoration: const BoxDecoration(
          color: kNothingBg,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.7),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Text('Выбрать трек-визитку',
                      style: TextStyle(
                          color: kNothingTextPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w900)),
                ),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: pool.length,
                    itemBuilder: (BuildContext c, int i) {
                      final Track t = pool[i];
                      return NothingTrackRow(
                        track: t,
                        onTap: () {
                          engine.setVisitingTrack(t);
                          Navigator.of(ctx).pop();
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _playlistsStrip(BuildContext context) {
    final List<PlaylistItem> pls = engine.playlists;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 0, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.only(right: 20),
            child: Text(
              'ПЛЕЙЛИСТЫ',
              style: TextStyle(
                color: kNothingTextMuted,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.8,
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 140,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(right: 20),
              itemCount: pls.length + 1,
              itemBuilder: (BuildContext ctx, int i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: BouncyTap(
                      onTap: () => _newPlaylist(context),
                      scale: 0.94,
                      child: Container(
                        width: 120,
                        decoration: BoxDecoration(
                          color: kNothingCard,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                              color: kNothingRed.withValues(alpha: 0.5)),
                        ),
                        child: const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Icon(Icons.add_rounded,
                                color: kNothingRed, size: 32),
                            SizedBox(height: 6),
                            Text('Новый',
                                style: TextStyle(
                                    color: kNothingRed,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                    ),
                  );
                }
                final PlaylistItem p = pls[i - 1];
                return Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: BouncyTap(
                    onTap: () => onOpenPlaylist?.call(p),
                    scale: 0.94,
                    child: SizedBox(
                      width: 120,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          TrackCoverBox(
                            url: p.collageCover,
                            size: 120,
                            radius: 16,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            p.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _newPlaylist(BuildContext context) async {
    final TextEditingController c = TextEditingController();
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        backgroundColor: kNothingCard,
        title: const Text('Новый плейлист',
            style: TextStyle(color: kNothingTextPrimary)),
        content: TextField(
          controller: c,
          autofocus: true,
          style: const TextStyle(color: kNothingTextPrimary),
          cursorColor: kNothingRed,
          decoration: const InputDecoration(
            hintText: 'Название',
            hintStyle: TextStyle(color: kNothingTextMuted),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена',
                style: TextStyle(color: kNothingTextSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child:
                const Text('Создать', style: TextStyle(color: kNothingRed)),
          ),
        ],
      ),
    );
    c.dispose();
    if (name != null && name.isNotEmpty) engine.createPlaylist(name);
  }
}

// === ПРОДОЛЖЕНИЕ В ЧАСТИ В (ArtistPageSheet + KChatSheet) ===
// === ПРОДОЛЖЕНИЕ lib/library_profile_artist.dart (Часть В) ===

// ────────────────────────── Экран 6: Страница артиста ──────────────────────────
Future<void> showArtistPage(
  BuildContext context,
  AppEngine engine,
  String artistName, {
  void Function(Track track, List<Track> queue, String from)? onPlay,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.85),
    builder: (BuildContext ctx) => ArtistPageSheet(
      engine: engine,
      artistName: artistName,
      onPlay: onPlay,
    ),
  );
}

class ArtistPageSheet extends StatefulWidget {
  final AppEngine engine;
  final String artistName;
  final void Function(Track track, List<Track> queue, String from)? onPlay;

  const ArtistPageSheet({
    super.key,
    required this.engine,
    required this.artistName,
    this.onPlay,
  });

  @override
  State<ArtistPageSheet> createState() => _ArtistPageSheetState();
}

class _ArtistPageSheetState extends State<ArtistPageSheet> {
  ArtistProfile? _artist;
  List<Track> _tracks = <Track>[];
  bool _loading = true;

  AppEngine get e => widget.engine;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ArtistProfile? prof = await e.loadArtist(widget.artistName);
    final List<Track> found =
        await e.catalog.searchMp3(widget.artistName, limit: 8);
    // Обогащаем обложками
    final List<Track> enriched = <Track>[];
    for (int i = 0; i < found.length; i++) {
      Track t = found[i];
      if (t.coverUrl == null) {
        final String? c = await e.catalog.fetchCover(t.artist, t.title);
        if (c != null) t = t.copyWith(coverUrl: c);
      }
      enriched.add(t);
    }
    if (!mounted) return;
    setState(() {
      _artist = prof ??
          ArtistProfile(
            id: widget.artistName,
            name: widget.artistName,
            listeners: 0,
            fans: 0,
          );
      _tracks = enriched;
      _loading = false;
    });
  }

  bool get _subscribed => e.subscribedArtists
      .any((ArtistProfile a) => a.name == widget.artistName);

  void _toggleSub() {
    final ArtistProfile a = _artist!;
    e.toggleSubscribe(a);
    setState(() {});
  }

  String _fmtCount(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  @override
  Widget build(BuildContext context) {
    final ArtistProfile? a = _artist;
    return Container(
      decoration: const BoxDecoration(
        color: kNothingBg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: _loading
            ? const SizedBox(
                height: 400,
                child: Center(
                  child: SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(kNothingRed),
                    ),
                  ),
                ),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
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
                    Center(
                      child: TrackCoverBox(
                        url: a?.imageUrl,
                        size: 140,
                        radius: 70,
                        showShadow: true,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Center(
                      child: Text(
                        a?.name ?? widget.artistName,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: kNothingTextPrimary,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _statsRow(a),
                    const SizedBox(height: 16),
                    _actionRow(context),
                    const SizedBox(height: 22),
                    const Text(
                      'ТОП-5 ТРЕКОВ',
                      style: TextStyle(
                        color: kNothingTextMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.6,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ..._tracks.take(5).toList().asMap().entries.map(
                      (MapEntry<int, Track> entry) {
                        final int i = entry.key;
                        final Track t = entry.value;
                        return NothingTrackRow(
                          track: t,
                          number: i + 1,
                          isPlaying: e.current?.id == t.id,
                          isLiked: e.isLiked(t),
                          onTap: () {
                            final void Function(Track, List<Track>, String)?
                                cb = widget.onPlay;
                            if (cb != null) {
                              cb(t, _tracks, 'Артист · ${a?.name ?? widget.artistName}');
                            }
                          },
                          onLike: () => e.toggleLike(t),
                          onDownload: () => e.downloadTrack(t),
                        );
                      },
                    ),
                    if (_tracks.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'Треки не найдены',
                          style: TextStyle(
                              color: kNothingTextSecondary, fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _statsRow(ArtistProfile? a) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: kNothingCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kNothingBorder),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: <Widget>[
          _statCol(_fmtCount(a?.listeners ?? 0), 'Слушателей'),
          Container(width: 1, height: 26, color: kNothingBorder),
          _statCol(_fmtCount(a?.fans ?? 0), 'Подписчиков'),
        ],
      ),
    );
  }

  Widget _statCol(String v, String l) {
    return Expanded(
      child: Column(
        children: <Widget>[
          Text(v,
              style: const TextStyle(
                  color: kNothingTextPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w900)),
          const SizedBox(height: 2),
          Text(l,
              style: const TextStyle(
                  color: kNothingTextMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _actionRow(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: BouncyTap(
            onTap: () {
              if (_tracks.isEmpty) return;
              final void Function(Track, List<Track>, String)? cb =
                  widget.onPlay;
              if (cb != null) {
                cb(_tracks.first, _tracks,
                    'Артист · ${_artist?.name ?? widget.artistName}');
              }
            },
            scale: 0.96,
            child: Container(
              height: 46,
              decoration: BoxDecoration(
                color: kNothingRed,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(Icons.play_arrow_rounded,
                      color: Colors.white, size: 20),
                  SizedBox(width: 6),
                  Text('Слушать',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w900)),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        BouncyTap(
          onTap: _toggleSub,
          scale: 0.94,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: _subscribed
                  ? kNothingRed.withValues(alpha: 0.16)
                  : kNothingCard,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _subscribed ? kNothingRed : kNothingBorder,
              ),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  _subscribed
                      ? Icons.check_rounded
                      : Icons.person_add_alt_1_rounded,
                  color: _subscribed ? kNothingRed : kNothingTextPrimary,
                  size: 16,
                ),
                const SizedBox(width: 6),
                Text(
                  _subscribed ? 'Подписан' : 'Подписаться',
                  style: TextStyle(
                    color:
                        _subscribed ? kNothingRed : kNothingTextPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        BouncyTap(
          onTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                backgroundColor: kNothingCard,
                content: Text(
                  'Волна по ${_artist?.name ?? widget.artistName} включена',
                  style: const TextStyle(color: kNothingTextPrimary),
                ),
              ),
            );
          },
          scale: 0.9,
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: kNothingCard,
              shape: BoxShape.circle,
              border: Border.all(color: kNothingBorder),
            ),
            child: const Icon(Icons.graphic_eq_rounded,
                color: kNothingRed, size: 22),
          ),
        ),
      ],
    );
  }
}

// ────────────────────────── K-Chat Sheet ──────────────────────────
Future<void> showKChatSheet(BuildContext context, AppEngine engine) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.85),
    builder: (BuildContext ctx) => KChatSheet(engine: engine),
  );
}

class KChatSheet extends StatefulWidget {
  final AppEngine engine;
  const KChatSheet({super.key, required this.engine});

  @override
  State<KChatSheet> createState() => _KChatSheetState();
}

class _KChatSheetState extends State<KChatSheet> {
  final TextEditingController _ctrl = TextEditingController();
  final ScrollController _scroll = ScrollController();
  Track? _attach;

  AppEngine get e => widget.engine;

  @override
  void initState() {
    super.initState();
    _attach = e.current;
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollBottom());
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollBottom() {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(
      _scroll.position.maxScrollExtent + 200,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  void _send() {
    final String txt = _ctrl.text.trim();
    if (txt.isEmpty && _attach == null) return;
    e.sendMessage(txt, attach: _attach);
    _ctrl.clear();
    setState(() => _attach = null);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollBottom());
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: e,
      builder: (BuildContext ctx, Widget? _) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.92,
          decoration: const BoxDecoration(
            color: kNothingBg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.only(
                  bottom: MediaQuery.of(context).viewInsets.bottom),
              child: Column(
                children: <Widget>[
                  const SizedBox(height: 10),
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
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: <Widget>[
                        const MatrixBadgeIcon(size: 36, letter: 'K'),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text('K-CHAT',
                                  style: TextStyle(
                                      color: kNothingTextPrimary,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.2)),
                              Text('Обмен треками в 1 тап',
                                  style: TextStyle(
                                      color: kNothingTextMuted,
                                      fontSize: 11)),
                            ],
                          ),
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
                  const SizedBox(height: 10),
                  Expanded(
                    child: e.chat.isEmpty
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.all(30),
                              child: Text(
                                'Отправьте первый трек или сообщение.\n'
                                'Тапните на прикреплённый трек — он заиграет.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    color: kNothingTextMuted,
                                    fontSize: 13,
                                    height: 1.5),
                              ),
                            ),
                          )
                        : ListView.builder(
                            controller: _scroll,
                            padding:
                                const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: e.chat.length,
                            itemBuilder: (BuildContext c, int i) {
                              final ChatMessageItem m = e.chat[i];
                              return _bubble(m);
                            },
                          ),
                  ),
                  if (_attach != null) _attachPreview(),
                  _inputBar(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _bubble(ChatMessageItem m) {
    return Align(
      alignment:
          m.isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(10),
        constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78),
        decoration: BoxDecoration(
          color: m.isMe
              ? kNothingRed.withValues(alpha: 0.14)
              : kNothingCard,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(14),
            topRight: const Radius.circular(14),
            bottomLeft: Radius.circular(m.isMe ? 14 : 4),
            bottomRight: Radius.circular(m.isMe ? 4 : 14),
          ),
          border: Border.all(
            color: m.isMe
                ? kNothingRed.withValues(alpha: 0.45)
                : kNothingBorder,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(m.author,
                style: TextStyle(
                    color:
                        m.isMe ? kNothingRed : kNothingTextSecondary,
                    fontSize: 10,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            if (m.text.isNotEmpty)
              Text(m.text,
                  style: const TextStyle(
                      color: kNothingTextPrimary,
                      fontSize: 13,
                      height: 1.4)),
            if (m.attachedTrack != null) ...<Widget>[
              const SizedBox(height: 8),
              BouncyTap(
                onTap: () {
                  final Track t = m.attachedTrack!;
                  e.playTrack(t, queue: <Track>[t], from: 'K-Chat');
                  Navigator.of(context).pop();
                },
                scale: 0.96,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: kNothingBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      TrackCoverBox(
                          url: m.attachedTrack!.coverUrl,
                          size: 40,
                          radius: 8),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              m.attachedTrack!.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: kNothingTextPrimary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800),
                            ),
                            Text(
                              m.attachedTrack!.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: kNothingTextMuted,
                                  fontSize: 10),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.play_circle_fill_rounded,
                          color: kNothingRed, size: 26),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _attachPreview() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: kNothingCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kNothingRed.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: <Widget>[
          TrackCoverBox(url: _attach!.coverUrl, size: 34, radius: 8),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${_attach!.artist} — ${_attach!.title}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: kNothingTextPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700),
            ),
          ),
          BouncyTap(
            onTap: () => setState(() => _attach = null),
            scale: 0.85,
            child: const Icon(Icons.close_rounded,
                color: kNothingTextMuted, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _inputBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      child: Row(
        children: <Widget>[
          BouncyTap(
            onTap: () => setState(() => _attach = e.current),
            scale: 0.88,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: kNothingCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: kNothingBorder),
              ),
              child: const Icon(Icons.attach_file_rounded,
                  color: kNothingTextSecondary, size: 20),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: kNothingCard,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: kNothingBorder),
              ),
              child: TextField(
                controller: _ctrl,
                style: const TextStyle(
                    color: kNothingTextPrimary, fontSize: 13),
                cursorColor: kNothingRed,
                minLines: 1,
                maxLines: 4,
                onSubmitted: (_) => _send(),
                decoration: const InputDecoration(
                  hintText: 'Сообщение…',
                  hintStyle: TextStyle(
                      color: kNothingTextMuted, fontSize: 13),
                  border: InputBorder.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          BouncyTap(
            onTap: _send,
            scale: 0.88,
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
    );
  }
}
// === КОНЕЦ lib/library_profile_artist.dart ===
