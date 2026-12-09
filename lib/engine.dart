// === НАЧАЛО lib/engine.dart ===
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

// ─────────────────────────── MusicCatalogService ───────────────────────────
// Поиск MP3-потоков (rus.hitmotop.com), обложки и артисты (api.deezer.com),
// очистка названий ВК от цензуры, автопоиск оригиналов, парсер ссылок ВК.
class MusicCatalogService {
  MusicCatalogService._();
  static final MusicCatalogService instance = MusicCatalogService._();

  final http.Client _client = http.Client();

  static const Map<String, String> _hitmotopHeaders = <String, String>{
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36',
    'Referer': 'https://rus.hitmotop.com/',
    'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
    'Accept-Language': 'ru-RU,ru;q=0.9,en;q=0.8',
  };

  static const Map<String, String> _deezerHeaders = <String, String>{
    'User-Agent': 'K-Sound/1.0 (Android)',
    'Accept': 'application/json',
  };

  static const Map<String, String> _vkHeaders = <String, String>{
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36',
    'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
    'Accept-Language': 'ru-RU,ru;q=0.9,en;q=0.8',
  };

  static final RegExp _titleRe =
      RegExp(r'<div class="track__title"[^>]*>([\s\S]*?)</div>');
  static final RegExp _artistRe =
      RegExp(r'<a[^>]*class="track__artist"[^>]*>([\s\S]*?)</a>');
  static final RegExp _mp3Re =
      RegExp(r'href="(https?://[^"]+?\.mp3[^"]*)"', caseSensitive: false);
  static final RegExp _htmlTagRe = RegExp(r'<[^>]+>');

  String _stripHtml(String s) => s.replaceAll(_htmlTagRe, '').trim();

  // ── Поиск MP3-потоков на hitmotop ──
  Future<List<Track>> searchMp3(String query, {int limit = 20}) async {
    try {
      final Uri uri = Uri.parse(
        'https://rus.hitmotop.com/search?q=${Uri.encodeQueryComponent(query)}',
      );
      final http.Response resp = await _client
          .get(uri, headers: _hitmotopHeaders)
          .timeout(const Duration(seconds: 15));
      if (resp.statusCode != 200) return <Track>[];
      final String html = utf8.decode(resp.bodyBytes, allowMalformed: true);

      final List<String> titles = _titleRe
          .allMatches(html)
          .map((Match m) => _stripHtml(m.group(1) ?? ''))
          .where((String s) => s.isNotEmpty)
          .toList();
      final List<String> artists = _artistRe
          .allMatches(html)
          .map((Match m) => _stripHtml(m.group(1) ?? ''))
          .where((String s) => s.isNotEmpty)
          .toList();
      final List<String> mp3s = _mp3Re
          .allMatches(html)
          .map((Match m) => m.group(1) ?? '')
          .where((String s) => s.isNotEmpty)
          .toList();

      final int n = min(mp3s.length, titles.length);
      final List<Track> out = <Track>[];
      for (int i = 0; i < n && out.length < limit; i++) {
        final String full = titles[i];
        String artist = i < artists.length ? artists[i] : '';
        String title = full;
        if (full.contains(' - ')) {
          final List<String> parts = full.split(' - ');
          if (artist.isEmpty || !full.contains(artist)) {
            artist = parts.first.trim();
            title = parts.sublist(1).join(' - ').trim();
          }
        }
        if (artist.isEmpty) artist = 'Неизвестный';
        if (title.isEmpty) title = 'Без названия';
        out.add(Track(
          id: 'hm_${DateTime.now().microsecondsSinceEpoch}_$i',
          title: title,
          artist: artist,
          url: mp3s[i],
          source: 'hitmotop',
        ));
      }
      return out;
    } catch (_) {
      return <Track>[];
    }
  }

  // ── HD-обложка через Deezer ──
  Future<String?> fetchCover(String artist, String title) async {
    try {
      final Uri uri = Uri.parse(
        'https://api.deezer.com/search?q='
        '${Uri.encodeQueryComponent('$artist $title')}&limit=1',
      );
      final http.Response resp = await _client
          .get(uri, headers: _deezerHeaders)
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return null;
      final dynamic json = jsonDecode(resp.body);
      if (json is! Map<String, dynamic>) return null;
      final dynamic data = json['data'];
      if (data is! List || data.isEmpty) return null;
      final dynamic first = data.first;
      if (first is! Map) return null;
      final dynamic album = first['album'];
      if (album is Map) {
        final dynamic xl = album['cover_xl'];
        final dynamic big = album['cover_big'];
        if (xl is String && xl.isNotEmpty) return xl;
        if (big is String && big.isNotEmpty) return big;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // ── Профиль артиста через Deezer ──
  Future<ArtistProfile?> fetchArtist(String name) async {
    try {
      final Uri uri = Uri.parse(
        'https://api.deezer.com/search/artist?q='
        '${Uri.encodeQueryComponent(name)}&limit=1',
      );
      final http.Response resp = await _client
          .get(uri, headers: _deezerHeaders)
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return null;
      final dynamic json = jsonDecode(resp.body);
      if (json is! Map<String, dynamic>) return null;
      final dynamic data = json['data'];
      if (data is! List || data.isEmpty) return null;
      final dynamic first = data.first;
      if (first is! Map) return null;
      final dynamic id = first['id'];
      final dynamic nm = first['name'];
      final dynamic pic = first['picture_xl'] ??
          first['picture_big'] ??
          first['picture_medium'];
      final dynamic fans = first['nb_fan'];
      final int fanCount = fans is int ? fans : 0;
      return ArtistProfile(
        id: id?.toString() ?? name,
        name: nm?.toString() ?? name,
        imageUrl: pic?.toString(),
        fans: fanCount,
        listeners: fanCount * 3,
      );
    } catch (_) {
      return null;
    }
  }

  // ── Очистка названия от цензуры ──
  static String cleanCensoredTitle(String s) {
    String r = s;
    for (final String mark in NothingPresets.censorshipMarks) {
      r = r.replaceAll(mark, '');
    }
    r = r.replaceAll(RegExp(r'\s{2,}'), ' ');
    r = r.replaceAll(RegExp(r'^[\-\s]+'), '');
    r = r.replaceAll(RegExp(r'[\-\s]+$'), '');
    return r.trim();
  }

  // ── Автопоиск полной версии (ORIG) для ВК-трека ──
  Future<Track?> findOriginal(Track vkTrack) async {
    final String cleanTitle = cleanCensoredTitle(vkTrack.title);
    final String q = '${vkTrack.artist} $cleanTitle'.trim();
    final List<Track> found = await searchMp3(q, limit: 1);
    if (found.isEmpty) return null;
    final Track hit = found.first;
    String? cover = await fetchCover(hit.artist, hit.title);
    cover ??= hit.coverUrl;
    return vkTrack.copyWith(
      url: hit.url,
      coverUrl: cover,
      title: cleanTitle,
      isOrig: true,
      source: 'hitmotop',
    );
  }

  // ── Парсер ВК-плейлиста по ссылке (без входа в аккаунт) ──
  Future<List<Track>> parseVkPlaylistByLink(String link) async {
    try {
      String url = link.trim();
      if (url.isEmpty) return <Track>[];
      if (!url.startsWith('http')) url = 'https://$url';

      String target = url;
      if (url.contains('vk.com/music/playlist/')) {
        final String tail = url.split('vk.com/music/playlist/').last;
        target = 'https://m.vk.com/audio?act=audio_playlist&id=$tail';
      } else if (url.contains('audio_playlist')) {
        target = url.replaceFirst('vk.com/', 'm.vk.com/');
      }

      final http.Response resp = await _client
          .get(Uri.parse(target), headers: _vkHeaders)
          .timeout(const Duration(seconds: 15));
      if (resp.statusCode != 200) return <Track>[];
      final String html = utf8.decode(resp.bodyBytes, allowMalformed: true);

      final List<Track> raw = <Track>[];
      int idx = 0;

      final RegExp audioAttr = RegExp(r'''data-audio="([^"]+)"''');
      for (final Match m in audioAttr.allMatches(html)) {
        String body = m.group(1) ?? '';
        body = body
            .replaceAll('&quot;', '"')
            .replaceAll('&amp;', '&')
            .replaceAll('&#039;', "'");
        try {
          final dynamic decoded = jsonDecode(body);
          if (decoded is List) {
            for (final dynamic item in decoded) {
              if (item is! Map) continue;
              final String performer = (item['performer'] ?? '').toString();
              final String title = (item['title'] ?? '').toString();
              if (title.isEmpty) continue;
              raw.add(Track(
                id: 'vk_${DateTime.now().microsecondsSinceEpoch}_${idx++}',
                title: cleanCensoredTitle(title),
                artist: performer.isEmpty ? 'ВК' : performer,
                source: 'vk',
              ));
            }
          }
        } catch (_) {}
      }

      if (raw.isEmpty) {
        final RegExp perfRe =
            RegExp(r'"performer":"([^"]+)"[^}]*?"title":"([^"]+)"');
        for (final Match m in perfRe.allMatches(html)) {
          final String performer = m.group(1) ?? '';
          final String title = m.group(2) ?? '';
          if (title.isEmpty) continue;
          raw.add(Track(
            id: 'vk_${DateTime.now().microsecondsSinceEpoch}_${idx++}',
            title: cleanCensoredTitle(title),
            artist: performer.isEmpty ? 'ВК' : performer,
            source: 'vk',
          ));
        }
      }

      return raw;
    } catch (_) {
      return <Track>[];
    }
  }
}

// ─────────────────────── KSoundIslandHandler ───────────────────────
class KSoundIslandHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  KSoundIslandHandler() {
    _player.playbackEventStream.listen((PlaybackEvent event) {
      final bool playing = _player.playing;
      playbackState.add(playbackState.value.copyWith(
        controls: <MediaControl>[
          MediaControl.skipToPrevious,
          playing ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: const <MediaAction>{MediaAction.seek},
        androidCompactActionIndices: const [0, 1, 2],
        processingState: _mapProcessingState(_player.processingState),
        playing: playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
      ));
    });
    _player.positionStream.listen((Duration pos) {
      playbackState.add(playbackState.value.copyWith(updatePosition: pos));
    });
    _player.currentIndexStream.listen((int? idx) {
      if (idx != null && idx < _currentTracks.length) {
        _updateMediaItem(_currentTracks[idx]);
      }
    });
    _player.processingStateStream.listen((ProcessingState state) {
      if (state == ProcessingState.completed) {
        playbackState.add(playbackState.value.copyWith(
          processingState: AudioProcessingState.completed,
          playing: false,
        ));
      }
    });
  }

  final AudioPlayer _player = AudioPlayer();
  AudioPlayer get player => _player;

  List<Track> _currentTracks = <Track>[];

  AudioProcessingState _mapProcessingState(ProcessingState s) {
    switch (s) {
      case ProcessingState.idle:
        return AudioProcessingState.idle;
      case ProcessingState.loading:
        return AudioProcessingState.loading;
      case ProcessingState.buffering:
        return AudioProcessingState.buffering;
      case ProcessingState.ready:
        return AudioProcessingState.ready;
      case ProcessingState.completed:
        return AudioProcessingState.completed;
    }
  }

  MediaItem _toMediaItem(Track t) => MediaItem(
        id: t.url ?? t.localPath ?? t.id,
        title: t.title,
        artist: t.artist,
        album: 'K-Sound',
        artUri: (t.coverUrl != null && t.coverUrl!.isNotEmpty)
            ? Uri.tryParse(t.coverUrl!)
            : null,
        duration: t.duration,
        extras: <String, dynamic>{'id': t.id},
      );

  void _updateMediaItem(Track t) {
    mediaItem.add(_toMediaItem(t));
  }

  Future<void> setTracksAndPlay(List<Track> tracks, int startIndex) async {
    _currentTracks = tracks;
    queue.add(tracks.map(_toMediaItem).toList());
    if (tracks.isEmpty) return;

    final List<AudioSource> sources = <AudioSource>[];
    for (final Track t in tracks) {
      final String? path = (t.localPath != null && t.localPath!.isNotEmpty)
          ? t.localPath
          : t.url;
      if (path == null || path.isEmpty) continue;
      if (path.startsWith('http')) {
        sources.add(AudioSource.uri(Uri.parse(path), tag: _toMediaItem(t)));
      } else {
        sources.add(AudioSource.file(path, tag: _toMediaItem(t)));
      }
    }
    if (sources.isEmpty) return;

    _updateMediaItem(tracks[startIndex]);
    try {
      final ConcatenatingAudioSource playlist = ConcatenatingAudioSource(children: sources);
      await _player.setAudioSource(
        playlist,
        initialIndex: startIndex.clamp(0, sources.length - 1),
        initialPosition: Duration.zero,
      );
      await _player.play();
    } catch (_) {}
  }

  Future<void> playAt(int index) async {
    if (index < 0 || index >= _currentTracks.length) return;
    try {
      await _player.seek(Duration.zero, index: index);
      await _player.play();
    } catch (_) {}
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> skipToNext() async {
    if (_player.hasNext) await _player.seekToNext();
    else if (_currentTracks.isNotEmpty) await _player.seek(Duration.zero, index: 0);
  }

  @override
  Future<void> skipToPrevious() async {
    if (_player.hasPrevious) await _player.seekToPrevious();
    else await _player.seek(Duration.zero);
  }

  Future<void> setLoopMode(LoopMode mode) => _player.setLoopMode(mode);

  Future<void> setPlayerShuffle(bool enabled) => _player.setShuffleModeEnabled(enabled);

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    if (shuffleMode == AudioServiceShuffleMode.none) {
      await _player.setShuffleModeEnabled(false);
    } else {
      await _player.setShuffleModeEnabled(true);
      if (shuffleMode == AudioServiceShuffleMode.all) await _player.shuffle();
    }
  }

  Future<void> stop() async {
    await _player.stop();
    await super.stop();
  }
}

// ───────────────────────────── AppEngine ─────────────────────────────
class AppEngine extends ChangeNotifier {
  AppEngine({
    required this.catalog,
    required this.island,
  });

  final MusicCatalogService catalog;
  final KSoundIslandHandler island;

  // ── Константы ключей SP ──
  static const String _kLiked = 'ks_liked';
  static const String _kHistory = 'ks_history';
  static const String _kPlaylists = 'ks_playlists';
  static const String _kChat = 'ks_chat';
  static const String _kNick = 'ks_nick';
  static const String _kUsername = 'ks_username';
  static const String _kRegDate = 'ks_regdate';
  static const String _kVisiting = 'ks_visiting';
  static const String _kRecOcc = 'ks_rec_occ';
  static const String _kRecInc = 'ks_rec_inc';
  static const String _kRecMood = 'ks_rec_mood';

  SharedPreferences? _sp;

  // ── Состояние ──
  bool isReady = false;
  List<Track> liked = <Track>[];
  List<Track> history = <Track>[];
  List<PlaylistItem> playlists = <PlaylistItem>[];
  List<ChatMessageItem> chat = <ChatMessageItem>[];
  List<ArtistProfile> subscribedArtists = <ArtistProfile>[];

  // Профиль
  String nick = 'KIRIKK';
  String username = '@kirikk';
  DateTime registered = DateTime(2024, 1, 1);
  int followers = 128;
  int following = 42;
  int guests = 7;
  Track? visitingTrack;

  // Настройки рекомендаций
  String recOccupation = 'В дороге';
  String recInclude = 'Любимое';
  String recMood = 'Бодрое';

  // Текущее воспроизведение
  Track? current;
  List<Track> currentQueue = <Track>[];
  int currentIndex = 0;
  String playingFrom = 'Рекомендации';
  bool isPlaying = false;
  bool isShuffle = false;
  bool isRepeatOne = false;
  Duration position = Duration.zero;
  Duration total = Duration.zero;

  // Прогресс VK-импорта
  bool isImporting = false;
  int importDone = 0;
  int importTotal = 0;
  String importPhase = '';

  // Чарты
  final Map<String, List<Track>> chartCache = <String, List<Track>>{};
  bool isLoadingChart = false;

  // ── Init ──
  Future<void> init() async {
    _sp = await SharedPreferences.getInstance();
    _loadAll();
    _bindPlayerStreams();
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
    isReady = true;
    notifyListeners();
  }

  void _bindPlayerStreams() {
    island.player.playingStream.listen((bool v) {
      isPlaying = v;
      notifyListeners();
    });
    island.player.positionStream.listen((Duration d) {
      position = d;
      notifyListeners();
    });
    island.player.durationStream.listen((Duration? d) {
      total = d ?? Duration.zero;
      notifyListeners();
    });
    island.player.currentIndexStream.listen((int? idx) {
      if (idx != null && idx < currentQueue.length) {
        currentIndex = idx;
        current = currentQueue[idx];
        _pushToHistory(current!);
        notifyListeners();
      }
    });
  }

  // ── Загрузка / сохранение ──
  void _loadAll() {
    final sp = _sp;
    if (sp == null) return;

    final String? rawLiked = sp.getString(_kLiked);
    if (rawLiked != null) {
      try {
        final dynamic j = jsonDecode(rawLiked);
        if (j is List) {
          liked = j
              .whereType<Map<dynamic, dynamic>>()
              .map((Map<dynamic, dynamic> m) => Track.fromJson(Map<String, dynamic>.from(m)))
              .toList();
        }
      } catch (_) {}
    }

    final String? rawHist = sp.getString(_kHistory);
    if (rawHist != null) {
      try {
        final dynamic j = jsonDecode(rawHist);
        if (j is List) {
          history = j
              .whereType<Map<dynamic, dynamic>>()
              .map((Map<dynamic, dynamic> m) => Track.fromJson(Map<String, dynamic>.from(m)))
              .toList();
        }
      } catch (_) {}
    }

    final String? rawPl = sp.getString(_kPlaylists);
    if (rawPl != null) {
      try {
        final dynamic j = jsonDecode(rawPl);
        if (j is List) {
          playlists = j
              .whereType<Map<dynamic, dynamic>>()
              .map((Map<dynamic, dynamic> m) => PlaylistItem.fromJson(Map<String, dynamic>.from(m)))
              .toList();
        }
      } catch (_) {}
    }

    final String? rawChat = sp.getString(_kChat);
    if (rawChat != null) {
      try {
        final dynamic j = jsonDecode(rawChat);
        if (j is List) {
          chat = j
              .whereType<Map<dynamic, dynamic>>()
              .map((Map<dynamic, dynamic> m) => ChatMessageItem.fromJson(Map<String, dynamic>.from(m)))
              .toList();
        }
      } catch (_) {}
    }

    nick = sp.getString(_kNick) ?? nick;
    username = sp.getString(_kUsername) ?? username;
    final String? rd = sp.getString(_kRegDate);
    if (rd != null) registered = DateTime.tryParse(rd) ?? registered;
    guests = sp.getInt(_kVisiting) ?? guests;
    recOccupation = sp.getString(_kRecOcc) ?? recOccupation;
    recInclude = sp.getString(_kRecInc) ?? recInclude;
    recMood = sp.getString(_kRecMood) ?? recMood;

    final String? vt = sp.getString('ks_visiting_track');
    if (vt != null) {
      try {
        final dynamic j = jsonDecode(vt);
        if (j is Map) visitingTrack = Track.fromJson(Map<String, dynamic>.from(j));
      } catch (_) {}
    }
  }

  Future<void> _saveLiked() async => _sp?.setString(
      _kLiked, jsonEncode(liked.map((Track t) => t.toJson()).toList()));
  Future<void> _saveHistory() async => _sp?.setString(
      _kHistory, jsonEncode(history.map((Track t) => t.toJson()).toList()));
  Future<void> _savePlaylists() async => _sp?.setString(_kPlaylists,
      jsonEncode(playlists.map((PlaylistItem p) => p.toJson()).toList()));
  Future<void> _saveChat() async => _sp?.setString(
      _kChat, jsonEncode(chat.map((ChatMessageItem m) => m.toJson()).toList()));

  // ── Лайк / дизлайк ──
  bool isLiked(Track t) => liked.any((Track x) => x.id == t.id);

  void toggleLike(Track t) {
    final int i = liked.indexWhere((Track x) => x.id == t.id);
    if (i >= 0) {
      liked.removeAt(i);
    } else {
      liked.insert(0, t.copyWith(isLiked: true));
    }
    _saveLiked();
    notifyListeners();
  }

  void dislikeCurrent() {
    if (current == null) return;
    final int i = liked.indexWhere((Track x) => x.id == current!.id);
    if (i >= 0) liked.removeAt(i);
    _saveLiked();
    next();
  }

  // ── История ──
  void _pushToHistory(Track t) {
    history.removeWhere((Track x) => x.id == t.id);
    history.insert(0, t);
    if (history.length > 200) history = history.sublist(0, 200);
    _saveHistory();
  }

  void clearHistory() {
    history.clear();
    _saveHistory();
    notifyListeners();
  }

  // ── Плейлисты ──
  PlaylistItem createPlaylist(String name) {
    final PlaylistItem p = PlaylistItem(
      id: 'pl_${DateTime.now().microsecondsSinceEpoch}',
      name: name,
    );
    playlists.insert(0, p);
    _savePlaylists();
    notifyListeners();
    return p;
  }

  void addTrackToPlaylist(PlaylistItem p, Track t) {
    if (p.tracks.any((Track x) => x.id == t.id)) return;
    p.tracks.add(t);
    _savePlaylists();
    notifyListeners();
  }

  void removePlaylist(PlaylistItem p) {
    playlists.remove(p);
    _savePlaylists();
    notifyListeners();
  }

  // ── Скачивание ──
  Future<Track?> downloadTrack(Track t) async {
    try {
      final String? src = t.url;
      if (src == null || src.isEmpty) return null;
      final Directory dir = await getApplicationDocumentsDirectory();
      final Directory musicDir = Directory('${dir.path}/ksound');
      if (!await musicDir.exists()) await musicDir.create(recursive: true);
      final String safe = '${t.artist}_${t.title}'
          .replaceAll(RegExp(r'[^\w\-]+'), '_')
          .trim();
      final String filePath = '${musicDir.path}/$safe.mp3';
      final File f = File(filePath);
      if (!await f.exists()) {
        final http.Response resp = await http.get(Uri.parse(src));
        if (resp.statusCode == 200) {
          await f.writeAsBytes(resp.bodyBytes);
        } else {
          return null;
        }
      }
      final Track downloaded = t.copyWith(isDownloaded: true, localPath: filePath);
      final int i = playlists.indexWhere((PlaylistItem p) => p.name == 'Скачанное');
      if (i >= 0) {
        if (!playlists[i].tracks.any((Track x) => x.id == t.id)) {
          playlists[i].tracks.add(downloaded);
        }
      } else {
        final PlaylistItem p = PlaylistItem(
          id: 'pl_dl_${DateTime.now().microsecondsSinceEpoch}',
          name: 'Скачанное',
          tracks: <Track>[downloaded],
        );
        playlists.insert(0, p);
      }
      _savePlaylists();
      notifyListeners();
      return downloaded;
    } catch (_) {
      return null;
    }
  }

  Future<void> downloadPlaylist(PlaylistItem p) async {
    for (final Track t in p.tracks) {
      if (!t.isDownloaded) await downloadTrack(t);
    }
  }

  // ── Локальные файлы ──
  Future<List<Track>> importLocalFile(String path, String name) async {
    final Track t = Track(
      id: 'loc_${DateTime.now().microsecondsSinceEpoch}',
      title: name,
      artist: 'Локальный файл',
      localPath: path,
      isDownloaded: true,
      source: 'local',
    );
    final int i = playlists.indexWhere((PlaylistItem p) => p.name == 'С телефона');
    if (i >= 0) {
      playlists[i].tracks.add(t);
    } else {
      playlists.insert(0, PlaylistItem(
        id: 'pl_loc_${DateTime.now().microsecondsSinceEpoch}',
        name: 'С телефона',
        tracks: <Track>[t],
      ));
    }
    _savePlaylists();
    notifyListeners();
    return <Track>[t];
  }

  // ── Воспроизведение ──
  Future<void> playTrack(Track t, {List<Track>? queue, String? from}) async {
    final List<Track> q = (queue == null || queue.isEmpty) ? <Track>[t] : queue;
    int idx = q.indexWhere((Track x) => x.id == t.id);
    if (idx < 0) idx = 0;
    currentQueue = q;
    current = q[idx];
    currentIndex = idx;
    if (from != null) playingFrom = from;
    try {
      await island.setTracksAndPlay(q, idx);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> togglePlay() async {
    if (isPlaying) {
      await island.pause();
    } else {
      await island.play();
    }
  }

  Future<void> next() async {
    if (currentQueue.isEmpty) return;
    int i = currentIndex + 1;
    if (i >= currentQueue.length) i = 0;
    await island.playAt(i);
  }

  Future<void> prev() async {
    if (currentQueue.isEmpty) return;
    int i = currentIndex - 1;
    if (i < 0) i = currentQueue.length - 1;
    await island.playAt(i);
  }

  Future<void> seekTo(Duration d) async {
    await island.seek(d);
  }

  void toggleShuffle() {
    isShuffle = !isShuffle;
    island.setPlayerShuffle(isShuffle);
    notifyListeners();
  }

  void toggleRepeatOne() {
    isRepeatOne = !isRepeatOne;
    island.setLoopMode(isRepeatOne ? LoopMode.one : LoopMode.off);
    notifyListeners();
  }

  // ── Рекомендации / чарты ──
  Future<void> loadChart(String category) async {
    if (chartCache.containsKey(category) && chartCache[category]!.isNotEmpty) return;
    isLoadingChart = true;
    notifyListeners();
    final List<String> kws = NothingPresets.chartKeywords[category] ?? <String>['музыка'];
    final List<Track> merged = <Track>[];
    for (final String k in kws) {
      final List<Track> part = await catalog.searchMp3(k, limit: 10);
      for (final Track t in part) {
        if (!merged.any((Track x) => x.title == t.title && x.artist == t.artist)) {
          merged.add(t);
        }
        if (merged.length >= 20) break;
      }
      if (merged.length >= 20) break;
    }
    // Обложки
    for (int i = 0; i < merged.length; i++) {
      if (merged[i].coverUrl == null) {
        final String? c = await catalog.fetchCover(merged[i].artist, merged[i].title);
        if (c != null) merged[i] = merged[i].copyWith(coverUrl: c);
      }
    }
    chartCache[category] = merged;
    isLoadingChart = false;
    notifyListeners();
  }

  Future<List<Track>> buildRecommendations() async {
    final String q = '$recOccupation $recMood';
    final List<Track> found = await catalog.searchMp3(q, limit: 20);
    final List<Track> out = <Track>[];
    if (recInclude == 'Любимое') {
      out.addAll(liked.take(6));
    } else if (recInclude == 'Популярное') {
      final List<Track> top = chartCache['Топ месяца'] ?? <Track>[];
      out.addAll(top.take(6));
    }
    for (final Track t in found) {
      if (!out.any((Track x) => x.title == t.title && x.artist == t.artist)) {
        out.add(t);
      }
      if (out.length >= 20) break;
    }
    for (int i = 0; i < out.length; i++) {
      if (out[i].coverUrl == null) {
        final String? c = await catalog.fetchCover(out[i].artist, out[i].title);
        if (c != null) out[i] = out[i].copyWith(coverUrl: c);
      }
    }
    return out;
  }

  Future<void> startRecommendations() async {
    final List<Track> recs = await buildRecommendations();
    if (recs.isEmpty) return;
    await playTrack(recs.first, queue: recs, from: 'Рекомендации');
  }

  void setRecOccupation(String v) {
    recOccupation = v;
    _sp?.setString(_kRecOcc, v);
    notifyListeners();
  }

  void setRecInclude(String v) {
    recInclude = v;
    _sp?.setString(_kRecInc, v);
    notifyListeners();
  }

  void setRecMood(String v) {
    recMood = v;
    _sp?.setString(_kRecMood, v);
    notifyListeners();
  }

  void resetRecSettings() {
    recOccupation = 'В дороге';
    recInclude = 'Любимое';
    recMood = 'Бодрое';
    _sp?.setString(_kRecOcc, recOccupation);
    _sp?.setString(_kRecInc, recInclude);
    _sp?.setString(_kRecMood, recMood);
    notifyListeners();
  }

  // ── VK-импорт ──
  Future<PlaylistItem?> importVkLink(String link) async {
    isImporting = true;
    importDone = 0;
    importTotal = 0;
    importPhase = 'Парсинг ВК…';
    notifyListeners();
    try {
      final List<Track> raw = await catalog.parseVkPlaylistByLink(link);
      if (raw.isEmpty) {
        isImporting = false;
        notifyListeners();
        return null;
      }
      return await _enrichVkTracks(raw, 'ВК плейлист');
    } catch (_) {
      isImporting = false;
      notifyListeners();
      return null;
    }
  }

  Future<PlaylistItem?> importVkFromList(List<Track> raw, String name) async {
    isImporting = true;
    importDone = 0;
    importTotal = 0;
    importPhase = 'Подготовка…';
    notifyListeners();
    return _enrichVkTracks(raw, name);
  }

  Future<PlaylistItem> _enrichVkTracks(List<Track> raw, String name) async {
    importTotal = raw.length;
    importDone = 0;
    importPhase = 'Оригиналы 0 / $importTotal';
    notifyListeners();

    final List<Track> enriched = <Track>[];
    for (int i = 0; i < raw.length; i++) {
      final Track vk = raw[i];
      Track finalTrack = vk;
      try {
        final Track? orig = await catalog.findOriginal(vk);
        if (orig != null) finalTrack = orig;
      } catch (_) {}
      if (finalTrack.coverUrl == null) {
        final String? c = await catalog.fetchCover(finalTrack.artist, finalTrack.title);
        if (c != null) finalTrack = finalTrack.copyWith(coverUrl: c);
      }
      enriched.add(finalTrack);
      importDone = i + 1;
      importPhase = 'Оригиналы $importDone / $importTotal';
      notifyListeners();
    }

    final PlaylistItem p = PlaylistItem(
      id: 'pl_vk_${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      tracks: enriched,
      isVkImported: true,
    );
    playlists.insert(0, p);
    await _savePlaylists();
    isImporting = false;
    importPhase = 'Готово';
    notifyListeners();
    return p;
  }

  // ── Чат ──
  void sendMessage(String text, {Track? attach}) {
    if (text.trim().isEmpty && attach == null) return;
    chat.add(ChatMessageItem(
      id: 'msg_${DateTime.now().microsecondsSinceEpoch}',
      author: nick,
      text: text.trim(),
      attachedTrack: attach,
      isMe: true,
    ));
    _saveChat();
    notifyListeners();
    // Автоответ
    Future<void>.delayed(const Duration(milliseconds: 1200), () {
      chat.add(ChatMessageItem(
        id: 'msg_${DateTime.now().microsecondsSinceEpoch}_bot',
        author: 'K-Bot',
        text: attach != null
            ? 'Хороший трек «${attach.title}» — добавлю в очередь 🎧'
            : 'Принял! Продолжаем слушать.',
        isMe: false,
      ));
      _saveChat();
      notifyListeners();
    });
  }

  // ── Профиль ──
  void updateProfile({String? newNick, String? newUsername}) {
    if (newNick != null && newNick.isNotEmpty) {
      nick = newNick;
      _sp?.setString(_kNick, nick);
    }
    if (newUsername != null && newUsername.isNotEmpty) {
      username = newUsername.startsWith('@') ? newUsername : '@$newUsername';
      _sp?.setString(_kUsername, username);
    }
    notifyListeners();
  }

  void setVisitingTrack(Track? t) {
    visitingTrack = t;
    if (t == null) {
      _sp?.remove('ks_visiting_track');
    } else {
      _sp?.setString('ks_visiting_track', jsonEncode(t.toJson()));
    }
    notifyListeners();
  }

  Future<void> toggleSubscribe(ArtistProfile a) async {
    final int i = subscribedArtists.indexWhere((ArtistProfile x) => x.id == a.id);
    if (i >= 0) {
      subscribedArtists.removeAt(i);
      a.isSubscribed = false;
    } else {
      a.isSubscribed = true;
      subscribedArtists.add(a);
    }
    notifyListeners();
  }

  // ── Получить артиста с Deezer ──
  Future<ArtistProfile?> loadArtist(String name) => catalog.fetchArtist(name);

  @override
  void dispose() {
    island.stop();
    super.dispose();
  }
}
// === КОНЕЦ lib/engine.dart ===
