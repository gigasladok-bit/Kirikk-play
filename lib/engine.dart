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
class MusicCatalogService {
  MusicCatalogService._();
  static final MusicCatalogService instance = MusicCatalogService._();

  final http.Client _client = http.Client();

  static const Map<String, String> _browserHeaders = <String, String>{
    'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36',
    'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,*/*;q=0.8',
    'Accept-Language': 'ru-RU,ru;q=0.9,en-US;q=0.8,en;q=0.7',
  };

  static const Map<String, String> _deezerHeaders = <String, String>{
    'User-Agent': 'K-Sound/1.0 (Android)',
    'Accept': 'application/json',
  };

  Future<List<Track>> searchMp3(String query, {int limit = 20}) async {
    final List<Track> deezerResults = await _searchDeezer(query, limit: limit);
    if (deezerResults.isNotEmpty) return deezerResults;
    return await _searchDirectMp3(query, limit: limit);
  }

  Future<List<Track>> _searchDeezer(String query, {int limit = 20}) async {
    try {
      final Uri uri = Uri.parse('https://api.deezer.com/search?q=${Uri.encodeQueryComponent(query)}&limit=$limit');
      final http.Response resp = await _client.get(uri, headers: _deezerHeaders).timeout(const Duration(seconds: 15));
      if (resp.statusCode != 200) return <Track>[];
      final dynamic json = jsonDecode(resp.body);
      if (json is! Map<String, dynamic>) return <Track>[];
      final dynamic data = json['data'];
      if (data is! List) return <Track>[];

      final List<Track> out = <Track>[];
      for (final dynamic item in data) {
        if (item is! Map) continue;
        final dynamic preview = item['preview'];
        if (preview == null || preview.toString().isEmpty) continue;
        final String title = (item['title'] ?? 'Без названия').toString();
        final Map<dynamic, dynamic>? artistMap = item['artist'];
        final String artist = artistMap != null ? (artistMap['name'] ?? 'Неизвестный').toString() : 'Неизвестный';
        final Map<dynamic, dynamic>? albumMap = item['album'];
        final String? cover = albumMap != null ? albumMap['cover_xl']?.toString() ?? albumMap['cover_big']?.toString() : null;
        out.add(Track(id: 'dz_${DateTime.now().microsecondsSinceEpoch}_${out.length}', title: title, artist: artist, url: preview.toString(), coverUrl: cover, source: 'deezer'));
      }
      return out;
    } catch (_) { return <Track>[]; }
  }

  Future<List<Track>> _searchDirectMp3(String query, {int limit = 20}) async {
    final List<String> urls = <String>['https://zvyki.com/search?q=${Uri.encodeQueryComponent(query)}', 'https://muzofond.fm/search/${Uri.encodeQueryComponent(query)}'];
    for (final String url in urls) {
      try {
        final http.Response resp = await _client.get(Uri.parse(url), headers: _browserHeaders).timeout(const Duration(seconds: 12));
        if (resp.statusCode != 200) continue;
        final String html = utf8.decode(resp.bodyBytes, allowMalformed: true);
        final RegExp mp3Re = RegExp(r'<a[^>]+href="([^"]+\.mp3[^"]*)"', caseSensitive: false);
        final List<String> mp3s = mp3Re.allMatches(html).map((Match m) => m.group(1) ?? '').where((String s) => s.startsWith('http')).toList();
        final List<Track> out = <Track>[];
        for (int i = 0; i < mp3s.length && out.length < limit; i++) {
          final String mp3 = mp3s[i];
          final String fileName = Uri.parse(mp3).pathSegments.last.replaceAll('.mp3', '').replaceAll('_', ' ');
          String artist = 'Неизвестный';
          String title = fileName;
          if (fileName.contains(' - ')) {
            final List<String> parts = fileName.split(' - ');
            artist = parts.first.trim();
            title = parts.sublist(1).join(' - ').trim();
          }
          out.add(Track(id: 'direct_${DateTime.now().microsecondsSinceEpoch}_$i', title: title, artist: artist, url: mp3, source: 'direct'));
        }
        if (out.isNotEmpty) return out;
      } catch (_) {}
    }
    return <Track>[];
  }

  Future<String?> fetchCover(String artist, String title) async {
    try {
      final Uri uri = Uri.parse('https://api.deezer.com/search?q=${Uri.encodeQueryComponent('$artist $title')}&limit=1');
      final http.Response resp = await _client.get(uri, headers: _deezerHeaders).timeout(const Duration(seconds: 10));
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
    } catch (_) { return null; }
  }

  Future<ArtistProfile?> fetchArtist(String name) async {
    try {
      final Uri uri = Uri.parse('https://api.deezer.com/search/artist?q=${Uri.encodeQueryComponent(name)}&limit=1');
      final http.Response resp = await _client.get(uri, headers: _deezerHeaders).timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return null;
      final dynamic json = jsonDecode(resp.body);
      if (json is! Map<String, dynamic>) return null;
      final dynamic data = json['data'];
      if (data is! List || data.isEmpty) return null;
      final dynamic first = data.first;
      if (first is! Map) return null;
      return ArtistProfile(
        id: first['id']?.toString() ?? name,
        name: first['name']?.toString() ?? name,
        imageUrl: first['picture_xl']?.toString() ?? first['picture_big']?.toString(),
        fans: first['nb_fan'] is int ? first['nb_fan'] : 0,
        listeners: (first['nb_fan'] is int ? first['nb_fan'] : 0) * 3,
      );
    } catch (_) { return null; }
  }

  static String cleanCensoredTitle(String s) {
    String r = s;
    for (final String mark in NothingPresets.censorshipMarks) { r = r.replaceAll(mark, ''); }
    return r.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
  }

  Future<Track?> findOriginal(Track vkTrack) async {
    final String cleanTitle = cleanCensoredTitle(vkTrack.title);
    final List<Track> found = await searchMp3('${vkTrack.artist} $cleanTitle', limit: 1);
    if (found.isEmpty) return null;
    final Track hit = found.first;
    return vkTrack.copyWith(url: hit.url, coverUrl: hit.coverUrl, title: cleanTitle, isOrig: true, source: 'deezer');
  }

  Future<List<Track>> parseVkPlaylistByLink(String link) async {
    try {
      final http.Response resp = await _client.get(Uri.parse(link.replaceFirst('vk.com', 'm.vk.com')), headers: _browserHeaders).timeout(const Duration(seconds: 15));
      if (resp.statusCode != 200) return <Track>[];
      final String html = utf8.decode(resp.bodyBytes, allowMalformed: true);
      final List<Track> raw = <Track>[];
      final RegExp audioAttr = RegExp(r'''data-audio="([^"]+)"''');
      for (final Match m in audioAttr.allMatches(html)) {
        String body = m.group(1) ?? '';
        body = body.replaceAll('&quot;', '"').replaceAll('&amp;', '&');
        try {
          final dynamic decoded = jsonDecode(body);
          if (decoded is List) {
            for (final dynamic item in decoded) {
              if (item is! Map) continue;
              final String title = (item['title'] ?? '').toString();
              if (title.isEmpty) continue;
              raw.add(Track(id: 'vk_${DateTime.now().microsecondsSinceEpoch}_${raw.length}', title: cleanCensoredTitle(title), artist: (item['performer'] ?? 'ВК').toString(), source: 'vk'));
            }
          }
        } catch (_) {}
      }
      return raw;
    } catch (_) { return <Track>[]; }
  }
}

// ─────────────────────── KSoundIslandHandler ───────────────────────
class KSoundIslandHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  KSoundIslandHandler() {
    _player.playbackEventStream.listen((PlaybackEvent event) {
      playbackState.add(playbackState.value.copyWith(
        controls: <MediaControl>[MediaControl.skipToPrevious, _player.playing ? MediaControl.pause : MediaControl.play, MediaControl.skipToNext],
        systemActions: const <MediaAction>{MediaAction.seek},
        androidCompactActionIndices: const [0, 1, 2],
        processingState: _mapProcessingState(_player.processingState),
        playing: _player.playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
      ));
    });
    _player.positionStream.listen((Duration pos) => playbackState.add(playbackState.value.copyWith(updatePosition: pos)));
    _player.currentIndexStream.listen((int? idx) {
      if (idx != null && idx < _currentTracks.length) mediaItem.add(_toMediaItem(_currentTracks[idx]));
    });
  }

  final AudioPlayer _player = AudioPlayer();
  List<Track> _currentTracks = <Track>[];

  AudioProcessingState _mapProcessingState(ProcessingState s) {
    switch (s) {
      case ProcessingState.idle: return AudioProcessingState.idle;
      case ProcessingState.loading: return AudioProcessingState.loading;
      case ProcessingState.buffering: return AudioProcessingState.buffering;
      case ProcessingState.ready: return AudioProcessingState.ready;
      case ProcessingState.completed: return AudioProcessingState.completed;
    }
  }

  MediaItem _toMediaItem(Track t) => MediaItem(
    id: t.url ?? t.localPath ?? t.id,
    title: t.title,
    artist: t.artist,
    album: 'K-Sound',
    artUri: t.coverUrl != null ? Uri.tryParse(t.coverUrl!) : null,
    duration: t.duration,
    extras: <String, dynamic>{'id': t.id},
  );

  Future<void> setTracksAndPlay(List<Track> tracks, int startIndex) async {
    _currentTracks = tracks;
    queue.add(tracks.map(_toMediaItem).toList());
    if (tracks.isEmpty) return;
    final List<AudioSource> sources = <AudioSource>[];
    for (final Track t in tracks) {
      final String? path = (t.localPath != null && t.localPath!.isNotEmpty) ? t.localPath : t.url;
      if (path == null || path.isEmpty) continue;
      sources.add(path.startsWith('http') ? AudioSource.uri(Uri.parse(path), tag: _toMediaItem(t)) : AudioSource.file(path, tag: _toMediaItem(t)));
    }
    if (sources.isEmpty) return;
    try {
      await _player.setAudioSource(ConcatenatingAudioSource(children: sources), initialIndex: startIndex.clamp(0, sources.length - 1), initialPosition: Duration.zero);
      await _player.play();
    } catch (_) {}
  }

  Future<void> playAt(int index) async {
    if (index >= 0 && index < _currentTracks.length) {
      await _player.seek(Duration.zero, index: index);
      await _player.play();
    }
  }

  @override Future<void> play() => _player.play();
  @override Future<void> pause() => _player.pause();
  @override Future<void> seek(Duration position) => _player.seek(position);
  @override Future<void> skipToNext() async { if (_player.hasNext) await _player.seekToNext(); else if (_currentTracks.isNotEmpty) await _player.seek(Duration.zero, index: 0); }
  @override Future<void> skipToPrevious() async { if (_player.hasPrevious) await _player.seekToPrevious(); else await _player.seek(Duration.zero); }
  Future<void> setLoopMode(LoopMode mode) => _player.setLoopMode(mode);
  Future<void> setPlayerShuffle(bool enabled) => _player.setShuffleModeEnabled(enabled);
  @override Future<void> setShuffleMode(AudioServiceShuffleMode mode) async { await _player.setShuffleModeEnabled(mode != AudioServiceShuffleMode.none); if (mode == AudioServiceShuffleMode.all) await _player.shuffle(); }
  Future<void> stop() async { await _player.stop(); await super.stop(); }
}

// ───────────────────────────── AppEngine ─────────────────────────────
class AppEngine extends ChangeNotifier {
  AppEngine({required this.catalog, required this.island});
  final MusicCatalogService catalog;
  final KSoundIslandHandler island;

  static const String _kLiked = 'ks_liked';
  static const String _kHistory = 'ks_history';
  static const String _kPlaylists = 'ks_playlists';
  static const String _kChat = 'ks_chat';
  static const String _kNick = 'ks_nick';
  static const String _kUsername = 'ks_username';
  static const String _kRegDate = 'ks_regdate';
  static const String _kRecOcc = 'ks_rec_occ';
  static const String _kRecInc = 'ks_rec_inc';
  static const String _kRecMood = 'ks_rec_mood';

  SharedPreferences? _sp;
  bool isReady = false;
  
  // Флаг регистрации
  bool isRegistered = false;

  List<Track> liked = <Track>[];
  List<Track> history = <Track>[];
  List<PlaylistItem> playlists = <PlaylistItem>[];
  List<ChatMessageItem> chat = <ChatMessageItem>[];
  List<ArtistProfile> subscribedArtists = <ArtistProfile>[];
  
  String nick = '';
  String username = '';
  DateTime registered = DateTime.now();
  int followers = 0;
  int following = 0;
  int guests = 0;
  Track? visitingTrack;

  String recOccupation = 'В дороге';
  String recInclude = 'Любимое';
  String recMood = 'Бодрое';
  Track? current;
  List<Track> currentQueue = <Track>[];
  int currentIndex = 0;
  String playingFrom = 'Рекомендации';
  bool isPlaying = false;
  bool isShuffle = false;
  bool isRepeatOne = false;
  Duration position = Duration.zero;
  Duration total = Duration.zero;
  bool isImporting = false;
  int importDone = 0;
  int importTotal = 0;
  String importPhase = '';
  final Map<String, List<Track>> chartCache = <String, List<Track>>{};
  bool isLoadingChart = false;

  Future<void> init() async {
    _sp = await SharedPreferences.getInstance();
    _loadAll();
    _bindPlayerStreams();
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
    isReady = true;
    notifyListeners();
  }

  // Запрещенные ники (типа системных)
  static const List<String> _bannedUsernames = ['admin', 'kirikk', 'ksound', 'support', 'root', 'moderator'];

  // Метод регистрации
  Future<String?> registerUser(String newNick, String rawUsername) async {
    final String cleanUsername = rawUsername.toLowerCase().replaceAll('@', '').trim();
    if (cleanUsername.length < 3) return 'Слишком короткий @username';
    if (_bannedUsernames.contains(cleanUsername)) return 'Этот @username уже занят';

    nick = newNick.trim();
    username = '@$cleanUsername';
    registered = DateTime.now();

    isRegistered = true;
    await _sp?.setString(_kNick, nick);
    await _sp?.setString(_kUsername, username);
    await _sp?.setString(_kRegDate, registered.toIso8601String());
    
    notifyListeners();
    return null; // null означает успех
  }

  void _bindPlayerStreams() {
    island.player.playingStream.listen((bool v) { isPlaying = v; notifyListeners(); });
    island.player.positionStream.listen((Duration d) { position = d; notifyListeners(); });
    island.player.durationStream.listen((Duration? d) { total = d ?? Duration.zero; notifyListeners(); });
    island.player.currentIndexStream.listen((int? idx) {
      if (idx != null && idx < currentQueue.length) {
        currentIndex = idx;
        current = currentQueue[idx];
        _pushToHistory(current!);
        notifyListeners();
      }
    });
  }

  void _loadAll() {
    final sp = _sp;
    if (sp == null) return;
    
    // Проверяем, зарегистрирован ли юзер
    final String? savedUser = sp.getString(_kUsername);
    if (savedUser != null && savedUser.isNotEmpty) {
      isRegistered = true;
      username = savedUser;
      nick = sp.getString(_kNick) ?? '';
      final String? rd = sp.getString(_kRegDate);
      if (rd != null) registered = DateTime.tryParse(rd) ?? DateTime.now();
    }

    final String? rawLiked = sp.getString(_kLiked);
    if (rawLiked != null) { try { final dynamic j = jsonDecode(rawLiked); if (j is List) liked = j.whereType<Map<dynamic, dynamic>>().map((Map<dynamic, dynamic> m) => Track.fromJson(Map<String, dynamic>.from(m))).toList(); } catch (_) {} }
    final String? rawHist = sp.getString(_kHistory);
    if (rawHist != null) { try { final dynamic j = jsonDecode(rawHist); if (j is List) history = j.whereType<Map<dynamic, dynamic>>().map((Map<dynamic, dynamic> m) => Track.fromJson(Map<String, dynamic>.from(m))).toList(); } catch (_) {} }
    final String? rawPl = sp.getString(_kPlaylists);
    if (rawPl != null) { try { final dynamic j = jsonDecode(rawPl); if (j is List) playlists = j.whereType<Map<dynamic, dynamic>>().map((Map<dynamic, dynamic> m) => PlaylistItem.fromJson(Map<String, dynamic>.from(m))).toList(); } catch (_) {} }
    
    recOccupation = sp.getString(_kRecOcc) ?? recOccupation;
    recInclude = sp.getString(_kRecInc) ?? recInclude;
    recMood = sp.getString(_kRecMood) ?? recMood;
    final String? vt = sp.getString('ks_visiting_track');
    if (vt != null) { try { final dynamic j = jsonDecode(vt); if (j is Map) visitingTrack = Track.fromJson(Map<String, dynamic>.from(j)); } catch (_) {} }
  }

  Future<void> _saveLiked() async => _sp?.setString(_kLiked, jsonEncode(liked.map((Track t) => t.toJson()).toList()));
  Future<void> _saveHistory() async => _sp?.setString(_kHistory, jsonEncode(history.map((Track t) => t.toJson()).toList()));
  Future<void> _savePlaylists() async => _sp?.setString(_kPlaylists, jsonEncode(playlists.map((PlaylistItem p) => p.toJson()).toList()));
  Future<void> _saveChat() async => _sp?.setString(_kChat, jsonEncode(chat.map((ChatMessageItem m) => m.toJson()).toList()));

  bool isLiked(Track t) => liked.any((Track x) => x.id == t.id);

  void toggleLike(Track t) {
    final int i = liked.indexWhere((Track x) => x.id == t.id);
    if (i >= 0) liked.removeAt(i); else liked.insert(0, t.copyWith(isLiked: true));
    _saveLiked();
    notifyListeners();
  }

  void dislikeCurrent() {
    if (current == null) return;
    liked.removeWhere((Track x) => x.id == current!.id);
    _saveLiked();
    next();
  }

  void _pushToHistory(Track t) {
    history.removeWhere((Track x) => x.id == t.id);
    history.insert(0, t);
    if (history.length > 200) history = history.sublist(0, 200);
    _saveHistory();
  }

  void clearHistory() { history.clear(); _saveHistory(); notifyListeners(); }

  PlaylistItem createPlaylist(String name) {
    final PlaylistItem p = PlaylistItem(id: 'pl_${DateTime.now().microsecondsSinceEpoch}', name: name);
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

  void removePlaylist(PlaylistItem p) { playlists.remove(p); _savePlaylists(); notifyListeners(); }

  Future<Track?> downloadTrack(Track t) async {
    try {
      if (t.url == null || t.url!.isEmpty) return null;
      final Directory dir = await getApplicationDocumentsDirectory();
      final Directory musicDir = Directory('${dir.path}/ksound');
      if (!await musicDir.exists()) await musicDir.create(recursive: true);
      final String safe = '${t.artist}_${t.title}'.replaceAll(RegExp(r'[^\w\-]+'), '_').trim();
      final String filePath = '${musicDir.path}/$safe.mp3';
      final File f = File(filePath);
      if (!await f.exists()) {
        final http.Response resp = await http.get(Uri.parse(t.url!));
        if (resp.statusCode == 200) await f.writeAsBytes(resp.bodyBytes); else return null;
      }
      final Track downloaded = t.copyWith(isDownloaded: true, localPath: filePath);
      final int i = playlists.indexWhere((PlaylistItem p) => p.name == 'Скачанное');
      if (i >= 0) {
        if (!playlists[i].tracks.any((Track x) => x.id == t.id)) playlists[i].tracks.add(downloaded);
      } else {
        playlists.insert(0, PlaylistItem(id: 'pl_dl_${DateTime.now().microsecondsSinceEpoch}', name: 'Скачанное', tracks: <Track>[downloaded]));
      }
      _savePlaylists();
      notifyListeners();
      return downloaded;
    } catch (_) { return null; }
  }

  Future<void> downloadPlaylist(PlaylistItem p) async { for (final Track t in p.tracks) { if (!t.isDownloaded) await downloadTrack(t); } }

  Future<List<Track>> importLocalFile(String path, String name) async {
    final Track t = Track(id: 'loc_${DateTime.now().microsecondsSinceEpoch}', title: name, artist: 'Локальный файл', localPath: path, isDownloaded: true, source: 'local');
    final int i = playlists.indexWhere((PlaylistItem p) => p.name == 'С телефона');
    if (i >= 0) playlists[i].tracks.add(t);
    else playlists.insert(0, PlaylistItem(id: 'pl_loc_${DateTime.now().microsecondsSinceEpoch}', name: 'С телефона', tracks: <Track>[t]));
    _savePlaylists();
    notifyListeners();
    return <Track>[t];
  }

  Future<void> playTrack(Track t, {List<Track>? queue, String? from}) async {
    final List<Track> q = (queue == null || queue.isEmpty) ? <Track>[t] : queue;
    int idx = q.indexWhere((Track x) => x.id == t.id);
    if (idx < 0) idx = 0;
    currentQueue = q;
    current = q[idx];
    currentIndex = idx;
    if (from != null) playingFrom = from;
    try { await island.setTracksAndPlay(q, idx); } catch (_) {}
    notifyListeners();
  }

  Future<void> togglePlay() async { if (isPlaying) await island.pause(); else await island.play(); }
  Future<void> next() async { if (currentQueue.isEmpty) return; int i = currentIndex + 1; if (i >= currentQueue.length) i = 0; await island.playAt(i); }
  Future<void> prev() async { if (currentQueue.isEmpty) return; int i = currentIndex - 1; if (i < 0) i = currentQueue.length - 1; await island.playAt(i); }
  Future<void> seekTo(Duration d) async => await island.seek(d);

  void toggleShuffle() { isShuffle = !isShuffle; island.setPlayerShuffle(isShuffle); notifyListeners(); }
  void toggleRepeatOne() { isRepeatOne = !isRepeatOne; island.setLoopMode(isRepeatOne ? LoopMode.one : LoopMode.off); notifyListeners(); }

  Future<void> loadChart(String category) async {
    if (chartCache.containsKey(category) && chartCache[category]!.isNotEmpty) return;
    isLoadingChart = true;
    notifyListeners();
    final List<String> kws = NothingPresets.chartKeywords[category] ?? <String>['музыка'];
    final List<Track> merged = <Track>[];
    for (final String k in kws) {
      final List<Track> part = await catalog.searchMp3(k, limit: 10);
      for (final Track t in part) {
        if (!merged.any((Track x) => x.title == t.title && x.artist == t.artist)) merged.add(t);
        if (merged.length >= 20) break;
      }
      if (merged.length >= 20) break;
    }
    chartCache[category] = merged;
    isLoadingChart = false;
    notifyListeners();
  }

  Future<List<Track>> buildRecommendations() async {
    final List<Track> found = await catalog.searchMp3('$recOccupation $recMood', limit: 20);
    final List<Track> out = <Track>[];
    if (recInclude == 'Любимое') out.addAll(liked.take(6));
    else if (recInclude == 'Популярное') out.addAll((chartCache['Топ месяца'] ?? <Track>[]).take(6));
    for (final Track t in found) {
      if (!out.any((Track x) => x.title == t.title && x.artist == t.artist)) out.add(t);
      if (out.length >= 20) break;
    }
    return out;
  }

  Future<void> startRecommendations() async {
    final List<Track> recs = await buildRecommendations();
    if (recs.isEmpty) return;
    await playTrack(recs.first, queue: recs, from: 'Рекомендации');
  }

  void setRecOccupation(String v) { recOccupation = v; _sp?.setString(_kRecOcc, v); notifyListeners(); }
  void setRecInclude(String v) { recInclude = v; _sp?.setString(_kRecInc, v); notifyListeners(); }
  void setRecMood(String v) { recMood = v; _sp?.setString(_kRecMood, v); notifyListeners(); }
  void resetRecSettings() { recOccupation = 'В дороге'; recInclude = 'Любимое'; recMood = 'Бодрое'; _sp?.setString(_kRecOcc, recOccupation); _sp?.setString(_kRecInc, recInclude); _sp?.setString(_kRecMood, recMood); notifyListeners(); }

  Future<PlaylistItem?> importVkLink(String link) async {
    isImporting = true; importDone = 0; importTotal = 0; importPhase = 'Парсинг ВК…'; notifyListeners();
    try {
      final List<Track> raw = await catalog.parseVkPlaylistByLink(link);
      if (raw.isEmpty) { isImporting = false; notifyListeners(); return null; }
      return await _enrichVkTracks(raw, 'ВК плейлист');
    } catch (_) { isImporting = false; notifyListeners(); return null; }
  }

  Future<PlaylistItem?> importVkFromList(List<Track> raw, String name) async {
    isImporting = true; importDone = 0; importTotal = 0; importPhase = 'Подготовка…'; notifyListeners();
    return _enrichVkTracks(raw, name);
  }

  Future<PlaylistItem> _enrichVkTracks(List<Track> raw, String name) async {
    importTotal = raw.length; importDone = 0; importPhase = 'Оригиналы 0 / $importTotal'; notifyListeners();
    final List<Track> enriched = <Track>[];
    for (int i = 0; i < raw.length; i++) {
      final Track vk = raw[i];
      Track finalTrack = vk;
      try { final Track? orig = await catalog.findOriginal(vk); if (orig != null) finalTrack = orig; } catch (_) {}
      enriched.add(finalTrack);
      importDone = i + 1; importPhase = 'Оригиналы $importDone / $importTotal'; notifyListeners();
    }
    final PlaylistItem p = PlaylistItem(id: 'pl_vk_${DateTime.now().microsecondsSinceEpoch}', name: name, tracks: enriched, isVkImported: true);
    playlists.insert(0, p);
    await _savePlaylists();
    isImporting = false; importPhase = 'Готово'; notifyListeners();
    return p;
  }

  void sendMessage(String text, {Track? attach}) {
    if (text.trim().isEmpty && attach == null) return;
    chat.add(ChatMessageItem(id: 'msg_${DateTime.now().microsecondsSinceEpoch}', author: nick, text: text.trim(), attachedTrack: attach, isMe: true));
    _saveChat();
    notifyListeners();
    Future<void>.delayed(const Duration(milliseconds: 1200), () {
      chat.add(ChatMessageItem(id: 'msg_${DateTime.now().microsecondsSinceEpoch}_bot', author: 'K-Bot', text: attach != null ? 'Хороший трек «${attach.title}» — добавлю в очередь 🎧' : 'Принял! Продолжаем слушать.', isMe: false));
      _saveChat();
      notifyListeners();
    });
  }

  // Изменять можно только Имя, @username уже нельзя!
  void updateProfile({String? newNick}) {
    if (newNick != null && newNick.isNotEmpty) {
      nick = newNick;
      _sp?.setString(_kNick, nick);
      notifyListeners();
    }
  }

  void setVisitingTrack(Track? t) {
    visitingTrack = t;
    if (t == null) _sp?.remove('ks_visiting_track');
    else _sp?.setString('ks_visiting_track', jsonEncode(t.toJson()));
    notifyListeners();
  }

  Future<void> toggleSubscribe(ArtistProfile a) async {
    final int i = subscribedArtists.indexWhere((ArtistProfile x) => x.id == a.id);
    if (i >= 0) { subscribedArtists.removeAt(i); a.isSubscribed = false; }
    else { a.isSubscribed = true; subscribedArtists.add(a); }
    notifyListeners();
  }

  Future<ArtistProfile?> loadArtist(String name) => catalog.fetchArtist(name);

  @override
  void dispose() { island.stop(); super.dispose(); }
}
// === КОНЕЦ lib/engine.dart ===
