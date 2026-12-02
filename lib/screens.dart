// === НАЧАЛО ШАГА 7 (SCREENS.DART ЧАСТЬ 1) ===
import 'dart:convert';
import 'dart:ui';
import 'main.dart';
import 'services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
          child: glassBox(
            padding: EdgeInsets.zero,
            radius: 20,
            tint: kCard,
            child: TextField(
              controller: _ctrl,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _doSearch(),
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Трек, исполнитель или альбом...',
                hintStyle: const TextStyle(color: Colors.white54),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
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
              ),
              onChanged: (_) => setState(() {}),
            ),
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
              padding: const EdgeInsets.only(bottom: 140),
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
        title: file.name.replaceAll(
          RegExp(r'\.(mp3|m4a|wav|ogg|flac)$', caseSensitive: false),
          '',
        ),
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
// === ХВОСТ ШАГА 7 ===
                  foregroundColor: kAccent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _importLocalFile,
                icon: const Icon(Icons.folder_open_rounded, size: 18),
                label: const Text('Из телефона'),
              ),
            ],
          ),
        ),
        if (list.isEmpty)
          const Expanded(
            child: Center(
              child: Text(
                'Пока нет скачанных треков.\nНажмите на стрелку скачивания в поиске.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white54),
              ),
            ),
          )
        else
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 140),
              itemCount: list.length,
              itemBuilder: (ctx, i) {
                final t = list[i];
                final isPlaying = a.current?.id == t.id;
                return ListTile(
                  onTap: () => a.playQueue(list, i),
                  leading: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: kCard,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isPlaying ? Icons.graphic_eq_rounded : Icons.offline_pin_rounded,
                      color: kAccent,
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
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, color: Colors.white54),
                    onPressed: () => a.removeCached(t),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
// === КОНЕЦ ШАГА 7 ===
// === НАЧАЛО ШАГА 8А (PROFILE + МУЛЬТИ-ИМПОРТ) ===
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();
  final TextEditingController _linkCtrl = TextEditingController();
  bool isAuthLoading = false;
  bool isImportingLink = false;
  String? _authError;
  String? _localEmail;

  @override
  void initState() {
    super.initState();
    _loadLocalUser();
  }

  Future<void> _loadLocalUser() async {
    final p = await SharedPreferences.getInstance();
    if (mounted) setState(() => _localEmail = p.getString('ksound_local_email'));
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _linkCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveLocalFallback(String email) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('ksound_local_email', email);
    if (mounted) setState(() => _localEmail = email);
  }

  Future<void> _signIn() async {
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text.trim();
    if (email.isEmpty || pass.isEmpty) {
      setState(() => _authError = 'Заполните Email и пароль');
      return;
    }
    if (pass.length < 6) {
      setState(() => _authError = 'Пароль должен быть не короче 6 символов');
      return;
    }
    setState(() {
      isAuthLoading = true;
      _authError = null;
    });
    try {
      await Supabase.instance.client.auth
          .signInWithPassword(email: email, password: pass)
          .timeout(const Duration(seconds: 6));
      await _saveLocalFallback(email);
      if (mounted) showAppSnack('Вход выполнен успешно', isError: false);
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (msg.contains('invalid login credentials')) {
        if (mounted) setState(() => _authError = 'Неверный логин или пароль');
      } else {
        await _saveLocalFallback(email);
        if (mounted) showAppSnack('Вход выполнен (автономный профиль K-Sound)', isError: false);
      }
    } finally {
      if (mounted) setState(() => isAuthLoading = false);
    }
  }

  Future<void> _signUp() async {
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text.trim();
    if (email.isEmpty || pass.isEmpty) {
      setState(() => _authError = 'Заполните Email и пароль');
      return;
    }
    if (pass.length < 6) {
      setState(() => _authError = 'Пароль должен быть не короче 6 символов');
      return;
    }
    setState(() {
      isAuthLoading = true;
      _authError = null;
    });
    try {
      await Supabase.instance.client.auth
          .signUp(email: email, password: pass)
          .timeout(const Duration(seconds: 6));
      await _saveLocalFallback(email);
      if (mounted) showAppSnack('Аккаунт K-Sound создан!', isError: false);
    } catch (_) {
      await _saveLocalFallback(email);
      if (mounted) showAppSnack('Локальный профиль K-Sound создан без VPN', isError: false);
    } finally {
      if (mounted) setState(() => isAuthLoading = false);
    }
  }

  Future<void> _signOut() async {
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (_) {}
    final p = await SharedPreferences.getInstance();
    await p.remove('ksound_local_email');
    if (mounted) setState(() => _localEmail = null);
  }

  Future<void> _importByLink() async {
    final link = _linkCtrl.text.trim();
    if (link.isEmpty) {
      showAppSnack('Вставьте ссылку на плейлист или трек');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => isImportingLink = true);
    try {
      final tracks = await ProxyMusicService.importFromUrl(link);
      if (tracks.isNotEmpty) {
        final merged = [...tracks, ...PrefsService.vkTracks];
        await PrefsService.saveVkTracks(merged);
        _linkCtrl.clear();
        if (mounted) {
          setState(() {});
          showAppSnack('Импортировано треков: ${tracks.length}!', isError: false);
        }
      } else {
        showAppSnack('Не удалось вытащить треки по этой ссылке. Попробуйте вставить списком в окне ВК/Импорт');
      }
    } catch (e) {
      showAppSnack('Ошибка импорта по ссылке: $e');
    } finally {
      if (mounted) setState(() => isImportingLink = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeEmail = SupaService.user?.email ?? _localEmail;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Профиль и Импорт', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
          const SizedBox(height: 14),
          glassBox(
            padding: const EdgeInsets.all(16),
            radius: 22,
            tint: kCard,
            child: activeEmail != null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const CircleAvatar(backgroundColor: kAccent, child: Icon(Icons.person, color: Colors.black)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Аккаунт K-Sound активен', style: TextStyle(color: Colors.white60, fontSize: 12)),
                                Text(activeEmail, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.redAccent, side: const BorderSide(color: Colors.redAccent)),
                          onPressed: _signOut,
                          child: const Text('Выйти из аккаунта'),
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Аккаунт K-Sound', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          hintText: 'Email',
                          filled: true,
                          fillColor: kBg,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _passCtrl,
                        obscureText: true,
                        decoration: InputDecoration(
                          hintText: 'Пароль (от 6 символов)',
                          filled: true,
                          fillColor: kBg,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                        ),
                      ),
                      if (_authError != null) ...[
                        const SizedBox(height: 8),
                        Text(_authError!, style: const TextStyle(color: Colors.redAccent, fontSize: 12.5)),
                      ],
                      const SizedBox(height: 12),
                      if (isAuthLoading)
                        const Center(child: CircularProgressIndicator(color: kAccent))
                      else
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: kAccent,
                                  foregroundColor: Colors.black,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                ),
                                onPressed: _signIn,
                                child: const Text('Войти', style: TextStyle(fontWeight: FontWeight.bold)),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: kAccent,
                                  side: const BorderSide(color: kAccent),
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                ),
                                onPressed: _signUp,
                                child: const Text('Регистрация'),
                              ),
                            ),
                          ],
// === ХВОСТ ШАГА 8А ===
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 14),
          glassBox(
            padding: const EdgeInsets.all(16),
            radius: 22,
            tint: kCard,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Мульти-импорт плейлистов', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                const Text(
                  'Яндекс Музыка, Spotify, SoundCloud, YouTube Music, ВК — вставь ссылку или открой ВК Музыку',
                  style: TextStyle(color: Colors.white60, fontSize: 12),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _linkCtrl,
                  decoration: InputDecoration(
                    hintText: 'https://yandex.ru... или spotify / soundcloud / yt',
                    hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
                    filled: true,
                    fillColor: kBg,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kAccent,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: isImportingLink ? null : _importByLink,
                  icon: isImportingLink
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                      : const Icon(Icons.link_rounded),
                  label: const Text('Загрузить по ссылке', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0077FF),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const VkWebViewScreen())),
                  icon: const Icon(Icons.music_note_rounded),
                  label: const Text('ВК Музыка + Импорт списком', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
// === КОНЕЦ ШАГА 8А ===
// === НАЧАЛО ШАГА 8Б-1 (VK WEBVIEW + ИМПОРТ СПИСКОМ) ===
class VkWebViewScreen extends StatefulWidget {
  const VkWebViewScreen({super.key});
  @override
  State<VkWebViewScreen> createState() => _VkWebViewScreenState();
}

class _VkWebViewScreenState extends State<VkWebViewScreen> {
  late final WebViewController _webCtrl;
  bool _loading = true;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    _webCtrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(
        'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.6478.122 Mobile Safari/537.36',
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (NavigationRequest req) {
            final url = req.url;
            if (url.startsWith('intent://') ||
                url.startsWith('vk://') ||
                (!url.startsWith('http://') && !url.startsWith('https://'))) {
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
          onPageStarted: (_) {
            if (mounted) setState(() => _loading = true);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
        ),
      )
      ..loadRequest(Uri.parse('https://vk.com'));
  }

  Future<void> _importFromPage() async {
    setState(() => _importing = true);
    try {
      final rawResult = await _webCtrl.runJavaScriptReturningResult('''
        (function() {
          var tracks = [];
          var seen = {};
          var rows = document.querySelectorAll('.audio_row, [data-audio], [class*="AudioRow"], [class*="TrackItem"], [class*="audio_item"], .ai_body');
          rows.forEach(function(r) {
            var titleEl = r.querySelector('.audio_row__title_inner, [class*="title"], [class*="Title"], .ai_title');
            var authorEl = r.querySelector('.audio_row__performers, [class*="artist"], [class*="Artist"], [class*="performer"], .ai_artist');
            var title = titleEl ? titleEl.innerText.trim() : '';
            var author = authorEl ? authorEl.innerText.trim() : '';
            if (title && !seen[author + '_' + title]) {
              seen[author + '_' + title] = true;
              tracks.push({title: title, author: author || 'ВК Музыка'});
            }
          });
          return JSON.stringify(tracks);
        })();
      ''');

      String cleaned = rawResult.toString();
      if (cleaned.startsWith('"') && cleaned.endsWith('"')) {
        cleaned = cleaned
            .substring(1, cleaned.length - 1)
            .replaceAll(r'\"', '"')
            .replaceAll(r'\\', r'\');
      }

      final parsed = jsonDecode(cleaned);
      if (parsed is List && parsed.isNotEmpty) {
        final imported = <Track>[];
        for (int i = 0; i < parsed.length; i++) {
          final item = parsed[i];
          if (item is Map) {
            imported.add(Track(
              id: 'vk_raw:${DateTime.now().millisecondsSinceEpoch}_$i',
              title: (item['title'] ?? '').toString(),
              author: (item['author'] ?? 'ВК Музыка').toString(),
            ));
          }
        }
        await PrefsService.saveVkTracks([...imported, ...PrefsService.vkTracks]);
        if (mounted) {
          showAppSnack('Импортировано треков из ВК: ${imported.length}', isError: false);
          Navigator.of(context).pop(true);
        }
      } else {
        showAppSnack('Откройте раздел «Музыка» в ВК, пролистайте треки и нажмите «Импорт»');
      }
    } catch (e) {
      showAppSnack('Ошибка импорта: $e');
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  void _openManualImportDialog() {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kCard,
        title: const Text('Импорт списка треков'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Вставь список треков (каждый с новой строки в формате «Исполнитель - Название»):',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              maxLines: 6,
              decoration: InputDecoration(
                hintText: 'MACAN - За всех\nMiyagi - Captain\nБаста - Сансара',
                hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
                filled: true,
                fillColor: kBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: kAccent, foregroundColor: Colors.black),
            onPressed: () async {
              final lines = ctrl.text.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
              if (lines.isEmpty) return;
              final imported = <Track>[];
              for (int i = 0; i < lines.length; i++) {
                final line = lines[i];
                final parts = line.split(RegExp(r'\s[-–—]\s'));
                final author = parts.length > 1 ? parts[0].trim() : 'ВК Музыка';
                final title = parts.length > 1 ? parts.sublist(1).join(' - ').trim() : line;
                imported.add(Track(
                  id: 'vk_raw:${DateTime.now().millisecondsSinceEpoch}_$i',
                  title: title,
                  author: author,
                ));
              }
              await PrefsService.saveVkTracks([...imported, ...PrefsService.vkTracks]);
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) {
                showAppSnack('Добавлено в плейлист: ${imported.length} треков', isError: false);
                Navigator.of(context).pop(true);
              }
            },
            child: const Text('Сохранить', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kBg,
        title: const Text('ВК Музыка', style: TextStyle(fontSize: 16)),
        actions: [
          IconButton(
            icon: const Icon(Icons.playlist_add_rounded, color: Colors.white70),
            tooltip: 'Вставить список вручную',
            onPressed: _openManualImportDialog,
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton.icon(
              style: TextButton.styleFrom(
                backgroundColor: kAccent,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: _importing ? null : _importFromPage,
              icon: _importing
                  ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                  : const Icon(Icons.download_for_offline_rounded, size: 18),
              label: const Text('Импорт', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _webCtrl),
          if (_loading) const LinearProgressIndicator(color: kAccent, backgroundColor: kCard),
        ],
      ),
    );
  }
}
// === КОНЕЦ ШАГА 8Б-1 ===
// === НАЧАЛО ШАГА 8Б-2 (СТЕКЛЯННЫЙ PLAYER SHEET) ===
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

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
        child: Container(
          decoration: BoxDecoration(
            color: kBg.withValues(alpha: 0.82),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            border: Border(
              top: BorderSide(color: kAccent.withValues(alpha: 0.3)),
            ),
          ),
          child: SafeArea(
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
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: kAccentOrange.withValues(alpha: 0.25),
                          blurRadius: 30,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: ClipRRect(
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
          ),
        ),
      ),
    );
  }
}
// === КОНЕЦ ШАГА 8Б-2 (ВЕСЬ ПРОЕКТ ГОТОВ!) ===
