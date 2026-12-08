// === НАЧАЛО ENGINE.DART ===
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';

class MusicCatalogService {
  static const Map<String, String> _headers = {
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/127.0.0.0 Mobile Safari/537.36',
    'Accept': 'text/html,application/json;q=0.9,*/*;q=0.8',
    'Accept-Language': 'ru-RU,ru;q=0.9,en;q=0.8',
  };

  static String cleanUncensoredQuery(String raw) {
    return raw
        .replaceAll(RegExp(r'\(clean\)|\(radio edit\)|\(цензура\)|\[clean\]', caseSensitive: false), '')
        .replaceAll(RegExp(r'\(feat\.[^)]*\)|feat\..*', caseSensitive: false), '')
        .replaceAll('*', '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static Future<List<Track>> searchTracks(String query) async {
    final cleanQ = cleanUncensoredQuery(query);
    if (cleanQ.isEmpty) return [];
    final encoded = Uri.encodeComponent(cleanQ);

    final results = await Future.wait([
      _searchHitmo('https://hitmotop.com', encoded),
      _searchDeezerCovers(encoded),
    ]);

    final mp3Tracks = results[0] as List<Track>;
    final coverMap = results[1] as Map<String, String>;

    for (final t in mp3Tracks) {
      final key = t.title.toLowerCase().trim();
      if (coverMap.containsKey(key) && t.coverUrl.isEmpty) {
        t.coverUrl = coverMap[key]!;
      } else if (coverMap.isNotEmpty && t.coverUrl.isEmpty) {
        t.coverUrl = coverMap.values.first;
      }
    }
    return mp3Tracks;
  }

  static Future<List<Track>> _searchHitmo(String base, String encoded) async {
    try {
      final res = await http
          .get(Uri.parse('$base/search?q=$encoded'), headers: _headers)
          .timeout(const Duration(seconds: 9));
      if (res.statusCode != 200) return [];

      final html = utf8.decode(res.bodyBytes, allowMalformed: true);
      final blocks = html.split('<li class="tracks__item');
      final list = <Track>[];

      for (int i = 1; i < blocks.length; i++) {
        final b = blocks[i];
        final mp3Match = RegExp(r'href="([^"]+\.mp3)"').firstMatch(b);
        if (mp3Match == null) continue;
        String mp3 = mp3Match.group(1)!;
        if (mp3.startsWith('/')) mp3 = '$base$mp3';

        final tMatch = RegExp(r'class="track__title"[^>]*>([\s\S]*?)</div>').firstMatch(b);
        final aMatch = RegExp(r'class="track__desc"[^>]*>([\s\S]*?)</div>').firstMatch(b);
        final imgMatch = RegExp(r'background-image:\s*url\(([^)]+)\)').firstMatch(b);

        final title = _stripHtml(tMatch?.group(1) ?? '');
        final author = _stripHtml(aMatch?.group(1) ?? 'Неизвестен');
        String thumb = (imgMatch?.group(1) ?? '').replaceAll("'", '').replaceAll('"', '').trim();
        if (thumb.startsWith('/')) thumb = '$base$thumb';
        if (title.isEmpty) continue;

        final color = NothingPresets.coverGlows[
            (title.hashCode.abs()) % NothingPresets.coverGlows.length];

        list.add(Track(
          id: 'mp3_${mp3.hashCode.abs()}',
          title: title,
          author: author,
          coverUrl: thumb.startsWith('http') ? thumb : '',
          streamUrl: mp3,
          glowColor: color,
          isUncensoredOrig: true,
        ));
      }
      return list;
    } catch (_) {
      return [];
    }
  }

  static Future<Map<String, String>> _searchDeezerCovers(String encoded) async {
    final map = <String, String>{};
    try {
      final res = await http
          .get(Uri.parse('https://deezer.com'))
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final items = (data['data'] as List?) ?? [];
        for (final item in items) {
          final title = (item['title']?.toString() ?? '').toLowerCase().trim();
          final cover = item['album']?['cover_big']?.toString() ??
              item['album']?['cover_medium']?.toString() ??
              '';
          if (title.isNotEmpty && cover.isNotEmpty) {
            map[title] = cover;
          }
        }
      }
    } catch (_) {}
    return map;
  }

  static Future<ArtistProfile> fetchArtistProfile(String artistName) async {
    final encoded = Uri.encodeComponent(artistName.trim());
    try {
      final res = await http
          .get(Uri.parse('https://deezer.com'))
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final list = (data['data'] as List?) ?? [];
        if (list.isNotEmpty) {
          final a = list.first;
          final fans = (a['nb_fan'] as int?) ?? 1250000;
          return ArtistProfile(
            name: a['name']?.toString() ?? artistName,
            avatarUrl: a['picture_big']?.toString() ?? a['picture_medium']?.toString() ?? '',
            listeners: '${fans * 2} слушателей в месяц',
            followers: '$fans подписчиков',
            themeColor: kNothingRed,
          );
        }
      }
    } catch (_) {}
    return ArtistProfile(
      name: artistName,
      avatarUrl: '',
      listeners: '1 480 200 слушателей в месяц',
      followers: '640 500 подписчиков',
      themeColor: kNothingRed,
    );
  }

  static Future<List<Track>> parseVkPlaylistByLink(String rawUrl) async {
    String url = rawUrl.trim();
    if (url.contains('https://vk.com')) {
      final parts = url.split('https://vk.com').last.split('?').first.split('_');
      if (parts.length >= 2) {
        final hash = parts.length >= 3 ? '&access_hash=${parts[2]}' : '';
        url = 'https://vk.com{parts[0]}_${parts[1]}$hash';
      }
    } else if (url.startsWith('https://vk.com')) {
      url = url.replaceFirst('https://vk.com', 'https://vk.com');
    }

    final res = await http.get(Uri.parse(url), headers: _headers).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) {
      throw Exception('Не удалось открыть плейлист. Проверьте, что он открыт для всех');
    }

    final html = utf8.decode(res.bodyBytes, allowMalformed: true);
    final extracted = <Track>[];

    final itemBlocks = html.split('class="audio_item');
    for (int i = 1; i < itemBlocks.length; i++) {
      final b = itemBlocks[i];
      final tMatch = RegExp(r'class="ai_title"[^>]*>([\s\S]*?)</span>').firstMatch(b);
      final aMatch = RegExp(r'class="ai_artist"[^>]*>([\s\S]*?)</span>').firstMatch(b);
      final title = _stripHtml(tMatch?.group(1) ?? '');
      final author = _stripHtml(aMatch?.group(1) ?? '');
      if (title.isEmpty) continue;

      extracted.add(Track(
        id: 'vk_${(author + title).hashCode.abs()}',
        title: title,
        author: author.isEmpty ? 'Неизвестен' : author,
        isUncensoredOrig: false,
      ));
    }

    if (extracted.isEmpty) {
      throw Exception('Треки не найдены. Возможно, плейлист закрыт настройками приватности');
    }
    return extracted;
  }

  static String _stripHtml(String s) {
    return s
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&quot;', '"')
        .replaceAll('&amp;', '&')
        .replaceAll('&#039;', "'")
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}

class KSoundIslandHandler extends BaseAudioHandler {
  final AudioPlayer _player;
  final VoidCallback onNext;
  final VoidCallback onPrev;

  KSoundIslandHandler(this._player, {required this.onNext, required this.onPrev}) {
    _player.playbackEventStream.listen(_broadcastState);
  }

  void updateTrackMediaItem(Track t) {
    mediaItem.add(MediaItem(
      id: t.id,
      album: t.album,
      title: t.title,
      artist: t.author,
      artUri: t.coverUrl.startsWith('http') ? Uri.parse(t.coverUrl) : null,
    ));
  }

  void _broadcastState(PlaybackEvent event) {
    final playing = _player.playing;
    playbackState.add(playbackState.value.copyWith(
      controls: [
        MediaControl.skipToPrevious,
        if (playing) MediaControl.pause else MediaControl.play,
        MediaControl.skipToNext,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
      },
      androidCompactActionIndices: const,[0,1,2]
      processingState: const {
        ProcessingState.idle: AudioProcessingState.idle,
        ProcessingState.loading: AudioProcessingState.loading,
        ProcessingState.buffering: AudioProcessingState.buffering,
        ProcessingState.ready: AudioProcessingState.ready,
        ProcessingState.completed: AudioProcessingState.completed,
      }[_player.processingState]!,
      playing: playing,
      updatePosition: _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed: _player.speed,
    ));
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> skipToNext() async => onNext();

  @override
  Future<void> skipToPrevious() async => onPrev();
}

class AppEngine extends ChangeNotifier {
  static final AppEngine instance = AppEngine._();
  AppEngine._();

  final AudioPlayer player = AudioPlayer();
  KSoundIslandHandler? _islandHandler;

  List<Track> queue = List.from(NothingPresets.initialTracks);
  int currentIndex = 0;
  bool isPlaying = false;
  bool isLoadingStream = false;
  bool shuffleMode = false;
  bool repeatOne = false;
  Duration position = Duration.zero;
  Duration duration = const Duration(minutes: 3, seconds: 15);

  List<Track> likedTracks = [];
  List<Track> downloadedTracks = [];
  List<Track> historyTracks = [];
  List<Track> importedVkTracks = [];
  List<PlaylistItem> customPlaylists = [];
  Track? profilePinTrack;

  String selectedActivity = 'В дороге';
  String selectedFilter = 'Любимое';
  String selectedMood = 'Бодрое';

  bool isResolvingVk = false;
  int resolveDone = 0;
  int resolveTotal = 0;

  String activeChartTab = 'Топ месяца';
  List<Track> chartTracks = [];
  bool isLoadingChart = false;

  List<ChatMessageItem> chatMessages = List.from(NothingPresets.demoChat);

  String? snackBanner;
  Timer? _snackTimer;

  Track get currentTrack => queue.isNotEmpty
      ? queue[currentIndex.clamp(0, queue.length - 1)]
      : NothingPresets.initialTracks.first;

  void notifyBanner(String msg) {
    snackBanner = msg;
    notifyListeners();
    _snackTimer?.cancel();
    _snackTimer = Timer(const Duration(seconds: 3), () {
      snackBanner = null;
      notifyListeners();
    });
  }

  Future<void> init() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());

    try {
      _islandHandler = await AudioService.init(
        builder: () => KSoundIslandHandler(
          player,
          onNext: nextTrack,
          onPrev: prevTrack,
        ),
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'com.kirikk.ksound.channel.audio',
          androidNotificationChannelName: 'K-Sound Playback',
          androidNotificationOngoing: true,
        ),
      );
    } catch (_) {}

    player.playerStateStream.listen((state) {
      isPlaying = state.playing;
      if (state.processingState == ProcessingState.completed) {
        if (repeatOne) {
          player.seek(Duration.zero);
          player.play();
        } else {
          nextTrack();
        }
      }
      notifyListeners();
    });

    player.positionStream.listen((pos) {
      position = pos;
      notifyListeners();
    });

    player.durationStream.listen((dur) {
      if (dur != null && dur.inMilliseconds > 0) {
        duration = dur;
        notifyListeners();
      }
    });

    await _loadPrefs();
    profilePinTrack ??= queue.first;
    loadChart(activeChartTab);
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    likedTracks = _decodeTrackList(prefs.getString('liked_tracks'));
    downloadedTracks = _decodeTrackList(prefs.getString('downloaded_tracks'))
        .where((t) => t.localPath != null && File(t.localPath!).existsSync())
        .toList();
    historyTracks = _decodeTrackList(prefs.getString('history_tracks'));
    importedVkTracks = _decodeTrackList(prefs.getString('imported_vk_tracks'));
    final pinRaw = prefs.getString('pin_track');
    if (pinRaw != null) {
      profilePinTrack = Track.fromJson(jsonDecode(pinRaw));
    }
  }

  List<Track> _decodeTrackList(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list.map((e) => Track.fromJson(e)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _savePrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('liked_tracks', jsonEncode(likedTracks.map((e) => e.toJson()).toList()));
    await prefs.setString('downloaded_tracks', jsonEncode(downloadedTracks.map((e) => e.toJson()).toList()));
    await prefs.setString('history_tracks', jsonEncode(historyTracks.map((e) => e.toJson()).toList()));
    await prefs.setString('imported_vk_tracks', jsonEncode(importedVkTracks.map((e) => e.toJson()).toList()));
    if (profilePinTrack != null) {
      await prefs.setString('pin_track', jsonEncode(profilePinTrack!.toJson()));
    }
  }

  Future<void> playQueue(List<Track> list, int index) async {
    if (list.isEmpty) return;
    queue = List.from(list);
    currentIndex = index.clamp(0, queue.length - 1);
    await _startCurrent();
  }

  Future<void> _startCurrent() async {
    final t = currentTrack;
    isLoadingStream = true;
    notifyListeners();

    historyTracks.removeWhere((e) => e.title == t.title && e.author == t.author);
    historyTracks.insert(0, t);
    if (historyTracks.length > 40) historyTracks.removeLast();
    _savePrefs();

    try {
      await player.stop();
      if (t.localPath != null && File(t.localPath!).existsSync()) {
        await player.setFilePath(t.localPath!);
      } else {
        if (t.streamUrl == null || t.streamUrl!.isEmpty) {
          final found = await MusicCatalogService.searchTracks('${t.author} ${t.title}');
          if (found.isNotEmpty) {
            t.streamUrl = found.first.streamUrl;
            if (t.coverUrl.isEmpty) t.coverUrl = found.first.coverUrl;
            t.isUncensoredOrig = true;
          } else {
            throw Exception('Оригинал трека не найден');
          }
        }
        await player.setAudioSource(
          AudioSource.uri(
            Uri.parse(t.streamUrl!),
            headers: const {
              'User-Agent': 'Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36',
              'Referer': 'https://hitmotop.com',
            },
          ),
        );
      }
      _islandHandler?.updateTrackMediaItem(t);
      await player.play();
    } catch (e) {
      notifyBanner('Ошибка воспроизведения: ${e.toString().replaceAll('Exception: ', '')}');
    } finally {
      isLoadingStream = false;
      notifyListeners();
    }
  }

  Future<void> togglePlay() async {
    if (isPlaying) {
      await player.pause();
    } else {
      if (player.processingState == ProcessingState.idle) {
        await _startCurrent();
      } else {
        await player.play();
      }
    }
  }

  Future<void> nextTrack() async {
    if (queue.isEmpty) return;
    if (shuffleMode && queue.length > 1) {
      currentIndex = (currentIndex + 2) % queue.length;
    } else {
      currentIndex = (currentIndex + 1) % queue.length;
    }
    await _startCurrent();
  }

  Future<void> prevTrack() async {
    if (queue.isEmpty) return;
    if (position.inSeconds > 4) {
      await player.seek(Duration.zero);
      return;
    }
    currentIndex = (currentIndex - 1 + queue.length) % queue.length;
    await _startCurrent();
  }

  bool isLiked(Track t) => likedTracks.any((e) => e.title == t.title && e.author == t.author);

  Future<void> toggleLike(Track t) async {
    if (isLiked(t)) {
      likedTracks.removeWhere((e) => e.title == t.title && e.author == t.author);
      notifyBanner('Удалено из «Мне нравится»');
    } else {
      likedTracks.insert(0, t);
      notifyBanner('Добавлено в «Мне нравится»');
    }
    await _savePrefs();
    notifyListeners();
  }

  bool isDownloaded(Track t) => downloadedTracks.any((e) => e.title == t.title && e.author == t.author);

  Future<void> downloadTrack(Track t) async {
    if (isDownloaded(t)) {
      notifyBanner('Трек уже в офлайн-кэше');
      return;
    }
    notifyBanner('Скачивание оригинала: ${t.title}...');
    try {
      if (t.streamUrl == null || t.streamUrl!.isEmpty) {
        final found = await MusicCatalogService.searchTracks('${t.author} ${t.title}');
        if (found.isNotEmpty) {
          t.streamUrl = found.first.streamUrl;
          if (t.coverUrl.isEmpty) t.coverUrl = found.first.coverUrl;
        }
      }
      if (t.streamUrl == null) throw Exception('Нет потока для скачивания');

      final res = await http.get(
        Uri.parse(t.streamUrl!),
        headers: const {
          'User-Agent': 'Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36',
          'Referer': 'https://hitmotop.com',
        },
      );
      if (res.statusCode != 200 || res.bodyBytes.length < 15000) {
        throw Exception('Файл не загрузился');
      }

      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/ksound_${t.id.hashCode.abs()}.mp3');
      await file.writeAsBytes(res.bodyBytes);

      final saved = Track(
        id: t.id,
        title: t.title,
        author: t.author,
        album: t.album,
        coverUrl: t.coverUrl,
        localPath: file.path,
        streamUrl: t.streamUrl,
        glowColor: t.glowColor,
        isUncensoredOrig: true,
      );
      downloadedTracks.insert(0, saved);
      await _savePrefs();
      notifyBanner('Сохранено офлайн: ${t.title}');
      notifyListeners();
    } catch (e) {
      notifyBanner('Ошибка кэша: ${e.toString().replaceAll('Exception: ', '')}');
    }
  }

  Future<void> importAndResolveUncensored(List<Track> rawVkTracks) async {
    if (rawVkTracks.isEmpty) return;
    isResolvingVk = true;
    resolveDone = 0;
    resolveTotal = rawVkTracks.length;
    importedVkTracks = List.from(rawVkTracks);
    notifyListeners();

    for (int i = 0; i < importedVkTracks.length; i++) {
      final item = importedVkTracks[i];
      try {
        final found = await MusicCatalogService.searchTracks('${item.author} ${item.title}');
        if (found.isNotEmpty) {
          item.streamUrl = found.first.streamUrl;
          if (found.first.coverUrl.isNotEmpty) {
            item.coverUrl = found.first.coverUrl;
          }
          item.isUncensoredOrig = true;
        }
      } catch (_) {}
      resolveDone = i + 1;
      notifyListeners();
    }

    isResolvingVk = false;
    await _savePrefs();
    notifyBanner('Импортировано ${importedVkTracks.length} треков (оригиналы без цензуры)');
    notifyListeners();
  }

  Future<void> pickLocalDeviceAudio() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.audio, allowMultiple: true);
    if (res == null || res.files.isEmpty) return;
    int added = 0;
    for (final f in res.files) {
      if (f.path == null) continue;
      final name = f.name.replaceAll(RegExp(r'\.(mp3|m4a|wav|flac|ogg)$', caseSensitive: false), '');
      final t = Track(
        id: 'local_${f.path.hashCode.abs()}',
        title: name,
        author: 'С телефона',
        localPath: f.path,
        isUncensoredOrig: true,
      );
      downloadedTracks.insert(0, t);
      added++;
    }
    await _savePrefs();
    notifyBanner('Добавлено с телефона: $added трек(ов)');
    notifyListeners();
  }

  Future<void> loadChart(String category) async {
    activeChartTab = category;
    isLoadingChart = true;
    notifyListeners();

    final queryMap = {
      'Топ месяца': 'хиты 2025 русский рэп',
      'Русский рэп': 'miyagi macan баста скриптонит',
      'Новинки': 'новинки музыки 2025',
      'Фонк и басы': 'phonk drift bass',
    };
    final q = queryMap[category] ?? 'хиты 2025';
    final res = await MusicCatalogService.searchTracks(q);
    chartTracks = res.isNotEmpty ? res : List.from(NothingPresets.initialTracks);
    isLoadingChart = false;
    notifyListeners();
  }

  Future<void> startRecommendationsFlow() async {
    notifyBanner('Собираем поток: $selectedActivity • $selectedMood');
    final query = '$selectedMood $selectedActivity музыка хиты';
    final found = await MusicCatalogService.searchTracks(query);
    if (found.isNotEmpty) {
      await playQueue(found, 0);
    } else {
      await playQueue(NothingPresets.initialTracks, 0);
    }
  }

  void setPinTrack(Track t) {
    profilePinTrack = t;
    _savePrefs();
    notifyBanner('Трек-визитка обновлён: ${t.title}');
    notifyListeners();
  }

  void createPlaylist(String title) {
    if (title.trim().isEmpty) return;
    customPlaylists.insert(
      0,
      PlaylistItem(
        id: 'pl_${DateTime.now().millisecondsSinceEpoch}',
        title: title.trim(),
        subtitle: '${likedTracks.length} треков',
        covers: likedTracks.take(4).map((e) => e.coverUrl).toList(),
        tracks: List.from(likedTracks.isNotEmpty ? likedTracks : NothingPresets.initialTracks),
      ),
    );
    notifyBanner('Плейлист «$title» создан');
    notifyListeners();
  }

  void sendChatMessage(String text) {
    if (text.trim().isEmpty) return;
    chatMessages.add(ChatMessageItem(
      sender: 'Кирилл',
      handle: '@kirikk_sound',
      time: 'Сейчас',
      text: text.trim(),
      attachedTrack: currentTrack,
    ));
    notifyListeners();
  }
}
// === КОНЕЦ ENGINE.DART ===
