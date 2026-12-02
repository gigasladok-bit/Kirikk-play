import 'services.dart';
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
                  foregroundColor: kAccent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _importLocalFile,
                icon: const Icon(Icons.folder_open_rounded, size: 18),
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();
  bool isAuthLoading = false;
  String? _authError;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  String _mapAuthError(Object e) {
    if (e is AuthException) {
      final msg = e.message.toLowerCase();
      if (msg.contains('invalid login credentials')) {
        return 'Неверный логин или пароль';
      }
      if (msg.contains('email not confirmed')) {
        return 'Email не подтверждён (проверьте почту)';
      }
      if (msg.contains('already registered') || msg.contains('user already exists')) {
        return 'Этот Email уже зарегистрирован';
      }
      return 'Ошибка авторизации: ${e.message}';
    }
    return 'Нет связи с сервером Supabase';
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
      await Supabase.instance.client.auth.signInWithPassword(
        email: email,
        password: pass,
      );
      if (mounted) {
        setState(() {});
        showAppSnack('Вход выполнен успешно', isError: false);
      }
    } catch (e) {
      if (mounted) setState(() => _authError = _mapAuthError(e));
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
      final res = await Supabase.instance.client.auth.signUp(
        email: email,
        password: pass,
      );
      if (mounted) {
        setState(() {});
        if (res.session != null) {
          showAppSnack('Аккаунт создан, вход выполнен!', isError: false);
        } else {
          showAppSnack('Регистрация успешна! Подтвердите Email в письме', isError: false);
        }
      }
    } catch (e) {
      if (mounted) setState(() => _authError = _mapAuthError(e));
    } finally {
      if (mounted) setState(() => isAuthLoading = false);
    }
  }

  Future<void> _signOut() async {
    try {
      await Supabase.instance.client.auth.signOut();
      if (mounted) setState(() {});
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final user = SupaService.user;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Профиль',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: kCard,
              borderRadius: BorderRadius.circular(20),
            ),
            child: user != null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const CircleAvatar(
                            backgroundColor: kAccent,
                            child: Icon(Icons.person, color: Colors.black),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Вы вошли в аккаунт',
                                  style: TextStyle(color: Colors.white60, fontSize: 12),
                                ),
                                Text(
                                  user.email ?? 'Пользователь K-Sound',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.redAccent,
                            side: const BorderSide(color: Colors.redAccent),
                          ),
                          onPressed: _signOut,
                          child: const Text('Выйти из аккаунта'),
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Синхронизация Supabase',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          hintText: 'Email',
                          filled: true,
                          fillColor: kBg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _passCtrl,
                        obscureText: true,
                        decoration: InputDecoration(
                          hintText: 'Пароль (от 6 символов)',
                          filled: true,
                          fillColor: kBg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      if (_authError != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _authError!,
                          style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                        ),
                      ],
                      const SizedBox(height: 14),
                      if (isAuthLoading)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(8.0),
                            child: CircularProgressIndicator(color: kAccent),
                          ),
                        )
                      else
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: kAccent,
                                  foregroundColor: Colors.black,
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: _signIn,
                                child: const Text(
                                  'Войти',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: kAccent,
                                  side: const BorderSide(color: kAccent),
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: _signUp,
                                child: const Text('Регистрация'),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
          ),
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();
  bool isAuthLoading = false;
  String? _authError;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  String _mapAuthError(Object e) {
    if (e is AuthException) {
      final msg = e.message.toLowerCase();
      if (msg.contains('invalid login credentials')) return 'Неверный логин или пароль';
      if (msg.contains('email not confirmed')) return 'Email не подтверждён (проверьте почту)';
      if (msg.contains('already registered') || msg.contains('user already exists')) {
        return 'Этот Email уже зарегистрирован';
      }
      return 'Ошибка авторизации: ${e.message}';
    }
    return 'Нет связи с сервером Supabase';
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
      await Supabase.instance.client.auth.signInWithPassword(email: email, password: pass);
      if (mounted) {
        setState(() {});
        showAppSnack('Вход выполнен успешно', isError: false);
      }
    } catch (e) {
      if (mounted) setState(() => _authError = _mapAuthError(e));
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
      final res = await Supabase.instance.client.auth.signUp(email: email, password: pass);
      if (mounted) {
        setState(() {});
        if (res.session != null) {
          showAppSnack('Аккаунт создан, вход выполнен!', isError: false);
        } else {
          showAppSnack('Регистрация успешна! Подтвердите Email в письме', isError: false);
        }
      }
    } catch (e) {
      if (mounted) setState(() => _authError = _mapAuthError(e));
    } finally {
      if (mounted) setState(() => isAuthLoading = false);
    }
  }

  Future<void> _signOut() async {
    try {
      await Supabase.instance.client.auth.signOut();
      if (mounted) setState(() {});
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final user = SupaService.user;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Профиль', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(20)),
            child: user != null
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
                                const Text('Вы вошли в аккаунт', style: TextStyle(color: Colors.white60, fontSize: 12)),
                                Text(user.email ?? 'Пользователь K-Sound',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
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
                      const Text('Синхронизация Supabase', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 12),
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
                      const SizedBox(height: 10),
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
                        const SizedBox(height: 10),
                        Text(_authError!, style: const TextStyle(color: Colors.redAccent, fontSize: 13)),
                      ],
                      const SizedBox(height: 14),
                      if (isAuthLoading)
                        const Center(child: Padding(padding: EdgeInsets.all(8.0), child: CircularProgressIndicator(color: kAccent)))
                      else
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: kAccent,
                                  foregroundColor: Colors.black,
                                  padding: const EdgeInsets.symmetric(vertical: 14),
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
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                ),
                                onPressed: _signUp,
                                child: const Text('Регистрация'),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(20)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Музыка ВКонтакте', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                const Text('Классический вход ://vk.com без ошибок URL-схем',
                    style: TextStyle(color: Colors.white60, fontSize: 12)),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0077FF),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const VkWebViewScreen())),
                  icon: const Icon(Icons.login_rounded),
class VkWebViewScreen extends StatefulWidget {
  const VkWebViewScreen({super.key});
  @override
  State<VkWebViewScreen> createState() => _VkWebViewScreenState();
}

class _VkWebViewScreenState extends State<VkWebViewScreen> {
  late final WebViewController _webCtrl;
  bool _loading = true;
  bool _redirectedToAudio = false;

  @override
  void initState() {
    super.initState();
    _webCtrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(
        'Mozilla/5.0 (Linux; Android 13; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36',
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
          onPageFinished: (String url) {
            if (mounted) setState(() => _loading = false);
            if (!_redirectedToAudio &&
                (url.contains('://vk.com') ||
                    url.contains('://vk.com') ||
                    url == 'https://vk.com')) {
              _redirectedToAudio = true;
              _webCtrl.loadRequest(Uri.parse('https://vk.comaudio'));
            }
          },
        ),
      )
      ..loadRequest(Uri.parse('https://vk.comlogin'));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kBg,
        title: const Text('ВКонтакте'),
        actions: [
          IconButton(
            icon: const Icon(Icons.music_note_rounded, color: kAccent),
            tooltip: 'Перейти к аудио',
            onPressed: () =>
                _webCtrl.loadRequest(Uri.parse('https://vk.comaudio')),
          ),
        ],
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _webCtrl),
          if (_loading)
            const LinearProgressIndicator(
              color: kAccent,
              backgroundColor: kCard,
            ),
        ],
      ),
    );
  }
}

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
