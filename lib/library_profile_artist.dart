// === НАЧАЛО LIBRARY_PROFILE_ARTIST.DART (ЧАСТЬ 7А) ===
import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'engine.dart';
import 'models.dart';
import 'widgets.dart';

// ЭКРАН 4: Медиатека
class LibraryScreen extends StatefulWidget {
  final void Function(String title, List<Track> tracks) onOpenPlaylist;
  final void Function(String artistName) onOpenArtist;

  const LibraryScreen({
    super.key,
    required this.onOpenPlaylist,
    required this.onOpenArtist,
  });

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final engine = AppEngine.instance;
    final tabs = ['Плейлисты', 'Скачанное', 'История'];

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 66, 18, 165),
      children: [
        const Text(
          'МЕДИАТЕКА',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.4,
          ),
        ),
        const SizedBox(height: 14),
        // Верхние вкладки-табы
        Row(
          children: List.generate(tabs.length, (i) {
            final active = _tabIndex == i;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: BouncyTap(
                onTap: () => setState(() => _tabIndex = i),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                  decoration: BoxDecoration(
                    color: active ? Colors.white : kNothingCard,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: active ? Colors.white : kNothingBorder),
                  ),
                  child: Text(
                    tabs[i],
                    style: TextStyle(
                      color: active ? Colors.black : Colors.white70,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 18),

        if (_tabIndex == 1) ...[
          if (engine.downloadedTracks.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  'Пока нет скачанных офлайн-треков',
                  style: TextStyle(color: Colors.white54),
                ),
              ),
            )
          else
            ...List.generate(engine.downloadedTracks.length, (i) {
              final t = engine.downloadedTracks[i];
              return NothingTrackRow(
                track: t,
                onTap: () => engine.playQueue(engine.downloadedTracks, i),
                onArtistTap: () => widget.onOpenArtist(t.author),
              );
            }),
        ] else if (_tabIndex == 2) ...[
          if (engine.historyTracks.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text('История прослушиваний пуста', style: TextStyle(color: Colors.white54)),
              ),
            )
          else
            ...List.generate(engine.historyTracks.length, (i) {
              final t = engine.historyTracks[i];
              return NothingTrackRow(
                track: t,
                onTap: () => engine.playQueue(engine.historyTracks, i),
                onArtistTap: () => widget.onOpenArtist(t.author),
              );
            }),
        ] else ...[
          // Плашка «Перенеси свою музыку»
          BouncyTap(
            onTap: () => _openVkImportSheet(context),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    kNothingRed.withValues(alpha: 0.25),
                    const Color(0xFF17171B),
                  ],
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: kNothingRed.withValues(alpha: 0.45)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Перенеси свою музыку',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: kNothingRed,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'БЕЗ ЦЕНЗУРЫ',
                          style: TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Импорт по ссылке или напрямую из ВК с автопоиском оригиналов',
                    style: TextStyle(color: Colors.white70, fontSize: 12.5),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _serviceChip('VK Музыка', const Color(0xFF0077FF)),
                      const SizedBox(width: 6),
                      _serviceChip('Яндекс', const Color(0xFFFFCC00)),
                      const SizedBox(width: 6),
                      _serviceChip('Spotify', const Color(0xFF1DB954)),
                      const SizedBox(width: 6),
                      _serviceChip('SoundCloud', const Color(0xFFFF5500)),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Системный список: Скачанное, С телефона, История
          _systemRow(
            icon: Icons.download_for_offline_rounded,
            title: 'Скачанное',
            trailing: '${engine.downloadedTracks.length}',
            onTap: () => setState(() => _tabIndex = 1),
          ),
          _systemRow(
            icon: Icons.smartphone_rounded,
            title: 'С телефона',
            trailing: 'Выбрать файлы',
            onTap: engine.pickLocalDeviceAudio,
          ),
          _systemRow(
            icon: Icons.history_rounded,
            title: 'История',
            trailing: '${engine.historyTracks.length}',
            onTap: () => setState(() => _tabIndex = 2),
          ),

          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'НЕДАВНИЕ',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.3,
                ),
              ),
              TextButton(
                onPressed: () => engine.notifyBanner('Режим сортировки медиатеки включён'),
                child: const Text(
                  'Изменить медиатеку',
                  style: TextStyle(color: kNothingRed, fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _playlistRow(
            title: 'Импортированный плейлист ВК',
            subtitle: '${engine.importedVkTracks.length} треков • Оригиналы',
            icon: Icons.cloud_done_rounded,
            onTap: () => widget.onOpenPlaylist('Импортированный плейлист', engine.importedVkTracks),
          ),
          _playlistRow(
            title: 'Мне нравится',
            subtitle: '${engine.likedTracks.length} треков',
            icon: Icons.favorite_rounded,
            onTap: () => widget.onOpenPlaylist(
              'Мне нравится',
              engine.likedTracks.isNotEmpty ? engine.likedTracks : NothingPresets.initialTracks,
            ),
          ),
          ...engine.customPlaylists.map(
            (pl) => _playlistRow(
              title: pl.title,
              subtitle: pl.subtitle,
              icon: Icons.queue_music_rounded,
              onTap: () => widget.onOpenPlaylist(pl.title, pl.tracks),
            ),
          ),
        ],
      ],
    );
  }

  Widget _serviceChip(String label, Color dot) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 6, height: 6, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _systemRow({
    required IconData icon,
    required String title,
    required String trailing,
    required VoidCallback onTap,
  }) {
    return BouncyTap(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: kNothingCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: kNothingBorder),
        ),
        child: Row(
          children: [
            Icon(icon, color: Colors.white, size: 21),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w600),
              ),
            ),
            Text(trailing, style: const TextStyle(color: Colors.white54, fontSize: 12.5)),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded, color: Colors.white38, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _playlistRow({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return BouncyTap(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: kNothingCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: kNothingBorder),
        ),
        child: Row(
          children: [
            MatrixBadgeIcon(icon: icon, bg: kNothingCardAlt),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                ],
              ),
            ),
            const Icon(Icons.play_circle_outline_rounded, color: Colors.white70, size: 24),
          ],
        ),
      ),
    );
  }

  void _openVkImportSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF121215),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => const VkDualImportSheet(),
    );
  }
}

class VkDualImportSheet extends StatefulWidget {
  const VkDualImportSheet({super.key});

  @override
  State<VkDualImportSheet> createState() => _VkDualImportSheetState();
}

class _VkDualImportSheetState extends State<VkDualImportSheet> {
  final TextEditingController _linkCtrl = TextEditingController();
  bool _loadingLink = false;
  bool _showWebView = false;
  WebViewController? _webCtrl;
  List<Track> _capturedWebTracks = [];

  Future<void> _importByLink() async {
    final url = _linkCtrl.text.trim();
    if (url.isEmpty) return;
    setState(() => _loadingLink = true);
    try {
      final raw = await MusicCatalogService.parseVkPlaylistByLink(url);
      if (!mounted) return;
      Navigator.pop(context);
      AppEngine.instance.importAndResolveUncensored(raw);
    } catch (e) {
      AppEngine.instance.notifyBanner(e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loadingLink = false);
    }
  }

  void _startDirectVkMusicBrowser() {
    _webCtrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(
          'Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/127.0.0.0 Mobile Safari/537.36')
      ..addJavaScriptChannel(
        'KSoundBridge',
        onMessageReceived: (msg) {
          try {
            final decoded = jsonDecode(msg.message) as List;
            final list = <Track>[];
            for (final item in decoded) {
              final title = (item['t'] ?? '').toString().trim();
              final author = (item['a'] ?? '').toString().trim();
              if (title.isEmpty) continue;
              list.add(Track(
                id: 'vk_${(author + title).hashCode.abs()}',
                title: title,
                author: author.isEmpty ? 'Неизвестен' : author,
                isUncensoredOrig: false,
              ));
            }
            if (mounted && list.isNotEmpty) {
              setState(() => _capturedWebTracks = list);
            }
          } catch (_) {}
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            _webCtrl?.runJavaScript('''
              (function() {
                if (window._ksoundHooked) return;
                window._ksoundHooked = true;
                setInterval(function() {
                  var out = [];
                  var seen = {};
                  document.querySelectorAll('.audio_item, .ai_body, [data-audio]').forEach(function(el) {
                    var tEl = el.querySelector('.ai_title, .audio_row__title_inner');
                    var aEl = el.querySelector('.ai_artist, .audio_row__performers');
                    if (tEl) {
                      var t = tEl.innerText.trim();
                      var a = aEl ? aEl.innerText.trim() : '';
                      var k = a + '|' + t;
                      if (t && !seen[k]) {
                        seen[k] = true;
                        out.push({t: t, a: a});
                      }
                    }
                  });
                  if (out.length > 0 && window.KSoundBridge) {
                    KSoundBridge.postMessage(JSON.stringify(out));
                  }
                }, 1500);
              })();
            ''');
          },
        ),
      )
      ..loadRequest(Uri.parse('https://vk.com'));

    setState(() => _showWebView = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_showWebView && _webCtrl != null) {
      return SizedBox(
        height: MediaQuery.of(context).size.height * 0.86,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const Expanded(
                    child: Text(
                      'ВК МУЗЫКА • ПРОКРУТИ ТРЕКИ',
                      style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800),
                    ),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kNothingRed,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                    onPressed: _capturedWebTracks.isEmpty
                        ? null
                        : () {
                            Navigator.pop(context);
                            AppEngine.instance.importAndResolveUncensored(_capturedWebTracks);
                          },
                    child: Text('Забрать (${_capturedWebTracks.length})'),
                  ),
                ],
              ),
            ),
            Expanded(child: WebViewWidget(controller: _webCtrl!)),
          ],
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'ИМПОРТ ИЗ ВК БЕЗ ЦЕНЗУРЫ',
            style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 1.1),
          ),
          const SizedBox(height: 6),
          const Text(
            'После переноса K-Sound сам найдёт полные оригинальные версии каждого трека на MP3-сервере.',
            style: TextStyle(color: Colors.white60, fontSize: 12.5),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _linkCtrl,
            style: const TextStyle(color: Colors.white, fontSize: 13.5),
            decoration: InputDecoration(
              hintText: 'Вставь ссылку https://vk.com...',
              hintStyle: const TextStyle(color: Colors.white38),
              filled: true,
              fillColor: kNothingCard,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: const BorderSide(color: kNothingBorder),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: const BorderSide(color: kNothingBorder),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              onPressed: _loadingLink ? null : _importByLink,
              child: _loadingLink
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Загрузить плейлист по ссылке', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: kNothingBorder),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              onPressed: _startDirectVkMusicBrowser,
              icon: const Icon(Icons.music_note_rounded, color: kNothingRed),
              label: const Text('Открыть сразу «Мою музыку» ВК'),
            ),
          ),
        ],
        // === НАЧАЛО ЧАСТИ 7Б ===
// ЭКРАН 5: Профиль пользователя
class ProfileScreen extends StatelessWidget {
  final void Function(String title, List<Track> tracks) onOpenPlaylist;

  const ProfileScreen({super.key, required this.onOpenPlaylist});

  @override
  Widget build(BuildContext context) {
    final engine = AppEngine.instance;
    final pin = engine.profilePinTrack ?? NothingPresets.initialTracks.first;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 60, 18, 165),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              icon: const Icon(Icons.ios_share_rounded, color: Colors.white),
              onPressed: () => engine.notifyBanner('Ссылка на профиль @kirikk_sound скопирована'),
            ),
            const Text(
              'ПРОФИЛЬ',
              style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.5),
            ),
            IconButton(
              icon: const Icon(Icons.settings_outlined, color: Colors.white),
              onPressed: () => engine.notifyBanner('K-Sound v3.0 • Nothing OS Edition'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Center(
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: kNothingRed, width: 2),
            ),
            child: const CircleAvatar(
              radius: 44,
              backgroundColor: kNothingCardAlt,
              child: Text(
                'K',
                style: TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _statCol('1 420', 'Подписчики', false),
            Container(width: 1, height: 26, color: Colors.white12, margin: const EdgeInsets.symmetric(horizontal: 20)),
            _statCol('84', 'Подписки', false),
            Container(width: 1, height: 26, color: Colors.white12, margin: const EdgeInsets.symmetric(horizontal: 20)),
            _statCol('19', 'Гости', true),
          ],
        ),
        const SizedBox(height: 14),
        const Center(
          child: Text(
            'KIRIKK',
            style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 1.2),
          ),
        ),
        const SizedBox(height: 4),
        const Center(
          child: Text(
            '@kirikk_sound • В K-Sound с 2025 г.',
            style: TextStyle(color: Colors.white54, fontSize: 12.5),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 44,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  ),
                  onPressed: () => engine.notifyBanner('Редактирование профиля'),
                  child: const Text('Изменить профиль', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 44,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: kNothingCard,
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: kNothingBorder),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  ),
                  onPressed: () => engine.notifyBanner('Тема: Nothing OS Dark + Signal Red'),
                  child: const Text('Оформление', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        const Text(
          'ТРЕК-ВИЗИТКА',
          style: TextStyle(color: Colors.white54, fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 1.4),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: kNothingCard,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: kNothingBorder),
          ),
          child: Row(
            children: [
              TrackCoverBox(url: pin.coverUrl, size: 50, radius: 14, glowColor: pin.glowColor),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(pin.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14.5)),
                    const SizedBox(height: 2),
                    Text(pin.author, style: const TextStyle(color: Colors.white54, fontSize: 12.5)),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 34),
                onPressed: () => engine.playQueue([pin], 0),
              ),
              TextButton(
                onPressed: () => _pickPinDialog(context),
                child: const Text('Сменить >', style: TextStyle(color: kNothingRed, fontSize: 12, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        const Text(
          'ПЛЕЙЛИСТЫ',
          style: TextStyle(color: Colors.white54, fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 1.4),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 124,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              BouncyTap(
                onTap: () => _createPlaylistDialog(context),
                child: Container(
                  width: 104,
                  margin: const EdgeInsets.only(right: 10),
                  decoration: BoxDecoration(
                    color: kNothingCard,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: kNothingBorder),
                  ),
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_rounded, color: kNothingRed, size: 30),
                      SizedBox(height: 6),
                      Text('Новый', style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
              _profilePlaylistCard(
                'Мне нравится',
                '${engine.likedTracks.length} треков',
                kNothingRed,
                () => onOpenPlaylist(
                  'Мне нравится',
                  engine.likedTracks.isNotEmpty ? engine.likedTracks : NothingPresets.initialTracks,
                ),
              ),
              _profilePlaylistCard(
                'Импорт ВК',
                '${engine.importedVkTracks.length} треков',
                const Color(0xFF232936),
                () => onOpenPlaylist('Импортированный плейлист', engine.importedVkTracks),
              ),
              ...engine.customPlaylists.map(
                (pl) => _profilePlaylistCard(
                  pl.title,
                  pl.subtitle,
                  kNothingCardAlt,
                  () => onOpenPlaylist(pl.title, pl.tracks),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _statCol(String val, String label, bool locked) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(val, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
            if (locked) ...[
              const SizedBox(width: 4),
              const Icon(Icons.lock_outline_rounded, color: kNothingRed, size: 13),
            ],
          ],
        ),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 11.5)),
      ],
    );
  }

  Widget _profilePlaylistCard(String title, String sub, Color bg, VoidCallback onTap) {
    return BouncyTap(
      onTap: onTap,
      child: Container(
        width: 132,
        margin: const EdgeInsets.only(right: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: bg.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: kNothingBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            const Icon(Icons.album_rounded, color: Colors.white, size: 26),
            const Spacer(),
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5)),
            const SizedBox(height: 2),
            Text(sub, style: const TextStyle(color: Colors.white60, fontSize: 11)),
          ],
        ),
      ),
    );
  }

  void _pickPinDialog(BuildContext context) {
    final engine = AppEngine.instance;
    final pool = [...engine.likedTracks, ...NothingPresets.initialTracks];
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF151518),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: pool.length,
        itemBuilder: (_, i) {
          final item = pool[i];
          return ListTile(
            leading: TrackCoverBox(url: item.coverUrl, size: 42, radius: 10),
            title: Text(item.title, style: const TextStyle(color: Colors.white)),
            subtitle: Text(item.author, style: const TextStyle(color: Colors.white54)),
            onTap: () {
              engine.setPinTrack(item);
              Navigator.pop(context);
            },
          );
        },
      ),
    );
  }

  void _createPlaylistDialog(BuildContext context) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF151518),
        title: const Text('Новый плейлист', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: ctrl,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: 'Название плейлиста',
            hintStyle: TextStyle(color: Colors.white38),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Отмена')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: kNothingRed, foregroundColor: Colors.white),
            onPressed: () {
              AppEngine.instance.createPlaylist(ctrl.text);
              Navigator.pop(context);
            },
            child: const Text('Создать'),
          ),
        ],
      ),
    );
  }
}

class ArtistPageSheet extends StatefulWidget {
  final String artistName;

  const ArtistPageSheet({super.key, required this.artistName});

  @override
  State<ArtistPageSheet> createState() => _ArtistPageSheetState();
}

class _ArtistPageSheetState extends State<ArtistPageSheet> {
  ArtistProfile? _profile;
  List<Track> _topTracks = [];
  bool _subscribed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final res = await Future.wait([
      MusicCatalogService.fetchArtistProfile(widget.artistName),
      MusicCatalogService.searchTracks(widget.artistName),
    ]);
    if (mounted) {
      setState(() {
        _profile = res[0] as ArtistProfile;
        _topTracks = (res[1] as List<Track>).take(5).toList();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final engine = AppEngine.instance;
    final p = _profile;

    return Container(
      height: MediaQuery.of(context).size.height * 0.88,
      decoration: const BoxDecoration(
        color: kNothingBg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: p == null
          ? const Center(child: CircularProgressIndicator(color: kNothingRed))
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)),
                  ),
                ),
                const SizedBox(height: 18),
                Center(
                  child: ClipOval(
                    child: Container(
                      width: 112,
                      height: 112,
                      color: kNothingCardAlt,
                      child: p.avatarUrl.startsWith('http')
                          ? CachedNetworkImage(imageUrl: p.avatarUrl, fit: BoxFit.cover)
                          : const Icon(Icons.person_rounded, color: Colors.white70, size: 52),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Center(
                  child: Text(
                    p.name,
                    style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900),
                  ),
                ),
                const SizedBox(height: 4),
                Center(
                  child: Text(
                    '${p.listeners} • ${p.followers}',
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      height: 46,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                        ),
                        onPressed: () {
                          if (_topTracks.isNotEmpty) engine.playQueue(_topTracks, 0);
                        },
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: const Text('Слушать', style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      height: 46,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: _subscribed ? kNothingRed.withValues(alpha: 0.2) : kNothingCard,
                          foregroundColor: Colors.white,
                          side: BorderSide(color: _subscribed ? kNothingRed : kNothingBorder),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                        ),
                        onPressed: () => setState(() => _subscribed = !_subscribed),
                        child: Text(
                          _subscribed ? 'Вы подписаны' : 'Подписаться',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    BouncyTap(
                      onTap: () {
                        if (_topTracks.isNotEmpty) engine.playQueue(_topTracks, 0);
                      },
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: const BoxDecoration(color: kNothingRed, shape: BoxShape.circle),
                        child: const Icon(Icons.waves_rounded, color: Colors.white, size: 22),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                const Text(
                  'ПОПУЛЯРНЫЕ ТРЕКИ',
                  style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 1.3),
                ),
                const SizedBox(height: 12),
                ...List.generate(_topTracks.length, (i) {
                  final tr = _topTracks[i];
                  return NothingTrackRow(
                    track: tr,
                    indexNumber: i + 1,
                    onTap: () => engine.playQueue(_topTracks, i),
                  );
                }),
              ],
            ),
    );
  }
}

class KChatSheet extends StatefulWidget {
  const KChatSheet({super.key});

  @override
  State<KChatSheet> createState() => _KChatSheetState();
}

class _KChatSheetState extends State<KChatSheet> {
  final TextEditingController _msgCtrl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppEngine.instance,
      builder: (context, _) {
        final engine = AppEngine.instance;
        return Container(
          height: MediaQuery.of(context).size.height * 0.78,
          padding: EdgeInsets.fromLTRB(18, 16, 18, MediaQuery.of(context).viewInsets.bottom + 16),
          decoration: const BoxDecoration(
            color: Color(0xFF111114),
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: [
              const Text(
                'K-CHAT • ПОДЕЛИТЬСЯ ТРЕКОМ',
                style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800, letterSpacing: 1.2),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.builder(
                  itemCount: engine.chatMessages.length,
                  itemBuilder: (_, i) {
                    final m = engine.chatMessages[i];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: kNothingCard,
                        borderRadius: BorderRadius.circular(20),
                border: Border.all(color: kNothingBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${m.sender} (${m.handle})',
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.5),
                              ),
                              Text(m.time, style: const TextStyle(color: Colors.white38, fontSize: 11)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(m.text, style: const TextStyle(color: Colors.white70, fontSize: 13.5)),
                          const SizedBox(height: 8),
                          BouncyTap(
                            onTap: () => engine.playQueue([m.attachedTrack], 0),
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: kNothingCardAlt,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.play_arrow_rounded, color: kNothingRed, size: 22),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${m.attachedTrack.title} — ${m.attachedTrack.author}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgCtrl,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'Написать и прикрепить текущий трек...',
                        hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
                        filled: true,
                        fillColor: kNothingCard,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.send_rounded, color: kNothingRed),
                    onPressed: () {
                      engine.sendChatMessage(_msgCtrl.text);
                      _msgCtrl.clear();
                    },
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
// === КОНЕЦ LIBRARY_PROFILE_ARTIST.DART ===

      ),
    );
  }
}
// === КОНЕЦ ЧАСТИ 7А ===
