// === НАЧАЛО ШАГА 3 (SERVICES.DART ЧАСТЬ 1) ===
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const Color kBg = Color(0xFF0E0E10);
const Color kCard = Color(0xFF1A1A1E);
const Color kNavBg = Color(0xFF202026);
const Color kAccent = Color(0xFFFFCC00);
const Color kAccentOrange = Color(0xFFFF7A00);

const String kSupabaseUrl = 'https://supabase.co';
const String kSupabaseKey = 'sb_publishable_Yf-AIZ7tSuMLQkDPBdIpHw_kZf71mph';

final GlobalKey<ScaffoldMessengerState> rootMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

void showAppSnack(String message, {bool isError = true}) {
  final state = rootMessengerKey.currentState;
  if (state == null) return;
  state.hideCurrentSnackBar();
  state.showSnackBar(
    SnackBar(
      content: Text(message, style: const TextStyle(color: Colors.white)),
      backgroundColor: isError ? const Color(0xFFB00020) : const Color(0xFF2E7D32),
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 3),
    ),
  );
}

class Track {
  final String id;
  final String title;
  final String author;
  final String? thumbUrl;
  final String? localPath;
  String? streamUrl;

  Track({
    required this.id,
    required this.title,
    required this.author,
    this.thumbUrl,
    this.localPath,
    this.streamUrl,
  });

  String get thumbnail => (thumbUrl != null && thumbUrl!.isNotEmpty)
      ? thumbUrl!
      : 'https://nadeko.net';

  MediaItem toMediaItem() => MediaItem(
        id: id,
        album: 'K-Sound',
        title: title,
        artist: author,
        artUri: Uri.tryParse(thumbnail),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'author': author,
        'thumbUrl': thumbUrl,
        'localPath': localPath,
      };

  factory Track.fromJson(Map<String, dynamic> j) => Track(
        id: j['id'] as String,
        title: j['title'] as String,
        author: j['author'] as String,
        thumbUrl: j['thumbUrl'] as String?,
        localPath: j['localPath'] as String?,
      );
}

class ProxyMusicService {
  static const List<String> audiusHosts = [
    'https://audius.co',
    'https://audius.co',
    'https://audius.co',
    'https://monophonic.digital',
  ];

  static const List<String> invidiousMirrors = [
    'https://nadeko.net',
    'https://nerdvpn.de',
    'https://datura.network',
    'https://privacyredirect.com',
    'https://artemislena.eu',
    'https://protokolla.fi',
  ];

  static const List<String> pipedMirrors = [
    'https://adminforge.de',
    'https://projectsegfau.lt',
    'https://kavin.rocks',
    'https://leptons.xyz',
  ];

  static const Map<String, String> _headers = {
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36',
    'Accept': 'application/json, text/html',
  };

  static Future<T> _firstSuccess<T>(List<Future<T>> futures) {
    final completer = Completer<T>();
    int remaining = futures.length;
    if (remaining == 0) {
      completer.completeError(Exception('Нет доступных серверов'));
      return completer.future;
    }
    for (final f in futures) {
      f.then((value) {
        if (!completer.isCompleted) completer.complete(value);
      }).catchError((_) {
        remaining--;
        if (remaining == 0 && !completer.isCompleted) {
          completer.completeError(Exception('Все зеркала недоступны'));
        }
      });
    }
    return completer.future;
  }

  static Future<List<Track>> search(String query) async {
    final encoded = Uri.encodeQueryComponent(query);
    final tasks = <Future<List<Track>>>[];

    for (final host in audiusHosts) {
      tasks.add(_searchAudius(host, encoded));
    }
    for (final base in invidiousMirrors) {
      tasks.add(_searchInvidious(base, encoded));
    }
    for (final base in pipedMirrors) {
      tasks.add(_searchPiped(base, encoded));
    }

    try {
      return await _firstSuccess(tasks).timeout(const Duration(seconds: 9));
    } catch (_) {
      throw Exception('Серверы музыки не ответили. Проверьте интернет или попробуйте другой запрос');
    }
  }

  static Future<List<Track>> _searchAudius(String host, String encoded) async {
    final uri = Uri.parse('$host/v1/tracks/search?query=$encoded&app_name=KSound');
    final res = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 7));
    if (res.statusCode == 200) {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      final list = decoded is Map ? decoded['data'] : null;
      if (list is List && list.isNotEmpty) {
        final tracks = <Track>[];
        for (final item in list) {
          if (item is Map) {
            final id = item['id']?.toString() ?? '';
            if (id.isEmpty) continue;
            final user = item['user'] is Map ? item['user'] as Map : {};
            final art = item['artwork'] is Map ? item['artwork'] as Map : {};
            final thumb = (art['480x480'] ?? art['150x150'] ?? '').toString();
            tracks.add(Track(
              id: 'audius:$id',
              title: (item['title'] ?? 'Без названия').toString(),
              author: (user['name'] ?? 'Неизвестен').toString(),
              thumbUrl: thumb.isNotEmpty ? thumb : null,
              streamUrl: '$host/v1/tracks/$id/stream?app_name=KSound',
            ));
          }
        }
        if (tracks.isNotEmpty) return tracks;
      }
    }
    throw Exception('empty');
  }

  static Future<List<Track>> _searchInvidious(String base, String encoded) async {
    final uri = Uri.parse('$base/api/v1/search?q=$encoded&type=video');
    final res = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 7));
    if (res.statusCode == 200) {
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      if (data is List && data.isNotEmpty) {
        final tracks = <Track>[];
        for (final item in data) {
          if (item is Map && item['type'] == 'video') {
            final vid = item['videoId']?.toString() ?? '';
            if (vid.isEmpty) continue;
            String thumb = '$base/vi/$vid/mqdefault.jpg';
            final thumbs = item['videoThumbnails'];
            if (thumbs is List && thumbs.isNotEmpty) {
              final rawUrl = thumbs.first['url']?.toString() ?? '';
              if (rawUrl.startsWith('/')) {
                thumb = '$base$rawUrl';
              } else if (rawUrl.isNotEmpty && !rawUrl.contains('ytimg.com')) {
                thumb = rawUrl;
              }
            }
            tracks.add(Track(
              id: vid,
              title: (item['title'] ?? 'Без названия').toString(),
              author: (item['author'] ?? 'Неизвестен').toString().replaceAll(' - Topic', '').trim(),
              thumbUrl: thumb,
            ));
          }
        }
        if (tracks.isNotEmpty) return tracks;
      }
    }
    throw Exception('empty');
  }

  static Future<List<Track>> _searchPiped(String base, String encoded) async {
    final uri = Uri.parse('$base/search?q=$encoded&filter=music_songs');
    final res = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 7));
    if (res.statusCode == 200) {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      final items = decoded is Map ? decoded['items'] : null;
      if (items is List && items.isNotEmpty) {
        final tracks = <Track>[];
        for (final item in items) {
          if (item is Map) {
            final url = item['url']?.toString() ?? '';
            final vid = url.contains('v=') ? url.split('v=').last : '';
            if (vid.isEmpty) continue;
            tracks.add(Track(
              id: vid,
              title: (item['title'] ?? 'Без названия').toString(),
              author: (item['uploaderName'] ?? 'Неизвестен').toString(),
              thumbUrl: item['thumbnail']?.toString(),
            ));
          }
        }
        if (tracks.isNotEmpty) return tracks;
      }
    }
    throw Exception('empty');
  }

  static Future<String> resolveAudioStream(String videoId) async {
    if (videoId.startsWith('audius:')) {
      final rawId = videoId.replaceFirst('audius:', '');
      return '${audiusHosts.first}/v1/tracks/$rawId/stream?app_name=KSound';
    }

    final tasks = <Future<String>>[];
    for (final base in invidiousMirrors) {
      tasks.add(_resolveInvidious(base, videoId));
    }
    for (final base in pipedMirrors) {
      tasks.add(_resolvePiped(base, videoId));
    }

    try {
      return await _firstSuccess(tasks).timeout(const Duration(seconds: 9));
    } catch (_) {
      throw Exception('Зеркала не вернули аудиопоток для этого трека');
    }
  }

  static Future<String> _resolveInvidious(String base, String videoId) async {
    final uri = Uri.parse('$base/api/v1/videos/$videoId');
    final res = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 7));
    if (res.statusCode == 200) {
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      if (data is Map && data['adaptiveFormats'] is List) {
        final formats = data['adaptiveFormats'] as List;
        Map? bestAudio;
        int bestBitrate = -1;
        for (final f in formats) {
          if (f is Map && (f['type']?.toString() ?? '').startsWith('audio/')) {
// === ХВОСТ ШАГА 3 ===
            final br = int.tryParse(f['bitrate']?.toString() ?? '0') ?? 0;
            if (br > bestBitrate) {
              bestBitrate = br;
              bestAudio = f;
            }
          }
        }
        if (bestAudio != null && bestAudio['url'] != null) {
          String rawUrl = bestAudio['url'].toString();
          if (rawUrl.startsWith('/')) rawUrl = '$base$rawUrl';
          if (rawUrl.contains('googlevideo.com')) {
            final itag = bestAudio['itag']?.toString() ?? '140';
            return '$base/latest_version?id=$videoId&itag=$itag&local=true';
          }
          return rawUrl.contains('local=true')
              ? rawUrl
              : '$rawUrl${rawUrl.contains('?') ? '&' : '?'}local=true';
        }
      }
    }
    throw Exception('empty');
  }

  static Future<String> _resolvePiped(String base, String videoId) async {
    final uri = Uri.parse('$base/streams/$videoId');
    final res = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 7));
    if (res.statusCode == 200) {
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      if (data is Map && data['audioStreams'] is List) {
        final streams = data['audioStreams'] as List;
        if (streams.isNotEmpty) {
          final url = streams.first['url']?.toString() ?? '';
          if (url.isNotEmpty) return url;
        }
      }
    }
    throw Exception('empty');
  }

  static Future<List<Track>> importFromUrl(String rawUrl) async {
    final url = rawUrl.trim();
    if (url.isEmpty) return [];

    if (url.contains('youtube.com') || url.contains('youtu.be') || url.contains('://youtube.com')) {
      final uri = Uri.tryParse(url);
      final listId = uri?.queryParameters['list'];
      if (listId != null && listId.isNotEmpty) {
        for (final base in pipedMirrors) {
          try {
            final res = await http
                .get(Uri.parse('$base/playlists/$listId'), headers: _headers)
                .timeout(const Duration(seconds: 7));
            if (res.statusCode == 200) {
              final data = jsonDecode(utf8.decode(res.bodyBytes));
              final related = data is Map ? data['relatedStreams'] : null;
              if (related is List && related.isNotEmpty) {
                return related.map((item) {
                  final u = item['url']?.toString() ?? '';
                  final vid = u.contains('v=') ? u.split('v=').last : '';
                  return Track(
                    id: vid.isNotEmpty ? vid : 'imp_${DateTime.now().millisecondsSinceEpoch}',
                    title: (item['title'] ?? 'Без названия').toString(),
                    author: (item['uploaderName'] ?? 'YouTube Music').toString(),
                    thumbUrl: item['thumbnail']?.toString(),
                  );
                }).toList();
              }
            }
          } catch (_) {}
        }
      }
    }

    final res = await http.get(Uri.parse(url), headers: {
      'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36',
      'Accept-Language': 'ru-RU,ru;q=0.9,en;q=0.8',
    }).timeout(const Duration(seconds: 10));

    final html = utf8.decode(res.bodyBytes, allowMalformed: true);
    final extracted = <Track>[];
    final seen = <String>{};

    final ogTitleMatch = RegExp(r'<meta[^>]+property="og:title"[^>]+content="([^"]+)"', caseSensitive: false).firstMatch(html);
    final ogDescMatch = RegExp(r'<meta[^>]+property="og:description"[^>]+content="([^"]+)"', caseSensitive: false).firstMatch(html);

    final trackRegex = RegExp(r'"title"\s*:\s*"([^"]{2,80})"[^}]{0,250}"(?:artists?|user|author)"\s*:\s*\[?\s*\{?\s*"?(?:name|username)"?\s*:\s*"([^"]{2,60})"', caseSensitive: false);
    for (final m in trackRegex.allMatches(html)) {
      final t = m.group(1)?.trim() ?? '';
      final a = m.group(2)?.trim() ?? '';
      if (t.isNotEmpty && a.isNotEmpty && !t.contains('http') && seen.add('$a-$t')) {
        extracted.add(Track(
          id: 'vk_raw:${DateTime.now().millisecondsSinceEpoch}_${extracted.length}',
          title: t,
          author: a,
        ));
      }
    }

    if (extracted.isNotEmpty) return extracted.take(60).toList();

    if (ogTitleMatch != null) {
      final rawTitle = ogTitleMatch.group(1)!.replaceAll('&quot;', '"').replaceAll('&#39;', "'").trim();
      if (rawTitle.isNotEmpty) {
        final parts = rawTitle.split(RegExp(r'\s[-–—|]\s'));
        final author = parts.length > 1 ? parts[0].trim() : (ogDescMatch?.group(1)?.split(',').first.trim() ?? 'Импорт');
        final title = parts.length > 1 ? parts[1].trim() : rawTitle;
        return [
          Track(
            id: 'vk_raw:${DateTime.now().millisecondsSinceEpoch}_0',
            title: title,
            author: author,
          )
        ];
      }
    }

    return [];
  }
}
// === КОНЕЦ ШАГА 3 ===
 // === НАЧАЛО ШАГА 4А (PREFS + CACHE + SUPA) ===
class PrefsService {
  static List<String> searchHistory = [];
  static List<String> likedTracksJson = [];
  static List<Track> vkTracks = [];

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    searchHistory = p.getStringList('searchHistory') ?? [];
    likedTracksJson = p.getStringList('likedTracks') ?? [];
    final rawVk = p.getString('vk_imported_tracks');
    if (rawVk != null) {
      try {
        final list = jsonDecode(rawVk) as List;
        vkTracks = list.map((e) => Track.fromJson(e)).toList();
      } catch (_) {}
    }
  }

  static Future<void> saveVkTracks(List<Track> tracks) async {
    vkTracks = tracks;
    final p = await SharedPreferences.getInstance();
    await p.setString(
        'vk_imported_tracks', jsonEncode(tracks.map((e) => e.toJson()).toList()));
  }

  static Future<void> addHistory(String q) async {
    if (q.trim().isEmpty) return;
    searchHistory.remove(q);
    searchHistory.insert(0, q);
    if (searchHistory.length > 10) searchHistory.removeLast();
    final p = await SharedPreferences.getInstance();
    await p.setStringList('searchHistory', searchHistory);
  }

  static Future<void> toggleLike(Track t) async {
    final p = await SharedPreferences.getInstance();
    final idx = likedTracksJson.indexWhere((raw) {
      try {
        return (jsonDecode(raw) as Map)['id'] == t.id;
      } catch (_) {
        return false;
      }
    });
    if (idx >= 0) {
      likedTracksJson.removeAt(idx);
    } else {
      likedTracksJson.add(jsonEncode(t.toJson()));
    }
    await p.setStringList('likedTracks', likedTracksJson);
  }

  static bool isLiked(Track t) {
    return likedTracksJson.any((raw) {
      try {
        return (jsonDecode(raw) as Map)['id'] == t.id;
      } catch (_) {
        return false;
      }
    });
  }

  static List<Track> getLikedTracks() {
    final res = <Track>[];
    for (final raw in likedTracksJson) {
      try {
        res.add(Track.fromJson(jsonDecode(raw)));
      } catch (_) {}
    }
    return res;
  }
}

class CacheService {
  static Future<List<Track>> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('cached_tracks');
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => Track.fromJson(e))
          .where((t) => t.localPath != null && File(t.localPath!).existsSync())
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> save(List<Track> tracks) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
        'cached_tracks', jsonEncode(tracks.map((e) => e.toJson()).toList()));
  }

  static Future<Track> download(
      Track t, String url, Function(double) onProgress) async {
    final dir = await getApplicationDocumentsDirectory();
    final f = File('${dir.path}/music_${t.id.replaceAll(':', '_')}.m4a');
    final client = http.Client();
    try {
      final req = http.Request('GET', Uri.parse(url));
      req.headers['User-Agent'] =
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36';
      final resp = await client.send(req).timeout(const Duration(seconds: 25));
      if (resp.statusCode >= 400) {
        throw Exception('Ошибка сервера при скачивании (${resp.statusCode})');
      }
      final total = resp.contentLength ?? 1;
      var recv = 0;
      final sink = f.openWrite();
      await for (final chunk in resp.stream) {
        sink.add(chunk);
        recv += chunk.length;
        if (total > 0) onProgress((recv / total).clamp(0.0, 1.0));
      }
      await sink.close();

      final size = await f.length();
      if (size < 50 * 1024) {
        if (await f.exists()) await f.delete();
        throw Exception('Скачан битый файл (< 50 КБ), зеркало недоступно');
      }

      return Track(
        id: t.id,
        title: t.title,
        author: t.author,
        thumbUrl: t.thumbUrl,
        localPath: f.path,
      );
    } catch (e) {
      if (await f.exists()) await f.delete();
      rethrow;
    } finally {
      client.close();
    }
  }
}

class SupaService {
  static SupabaseClient get c => Supabase.instance.client;
  static User? get user {
    try {
      return c.auth.currentUser;
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveTrack(Track t) async {
    if (user == null) return;
    try {
      await c.from('user_tracks').upsert({
        'user_id': user!.id,
        'track_id': t.id,
        'title': t.title,
        'author': t.author,
      });
    } catch (_) {}
  }

  static Future<List<Track>> loadTracks() async {
    if (user == null) return [];
    final data = await c.from('user_tracks').select().eq('user_id', user!.id);
    return (data as List)
        .map((e) => Track(
              id: e['track_id'],
              title: e['title'],
              author: e['author'],
            ))
        .toList();
  }
}
// === КОНЕЦ ШАГА 4А ===
// === НАЧАЛО ШАГА 4Б (AUDIO SERVICE + IQOO ISLAND) ===
class AudioService extends ChangeNotifier {
  static final AudioService instance = AudioService._();
  AudioService._();

  final AudioPlayer player = AudioPlayer();
  List<Track> queue = [];
  int currentIndex = -1;
  bool isShuffle = false;
  bool isLoadingStream = false;
  bool _isAdvancing = false;
  final Set<String> downloading = {};
  List<Track> cachedTracks = [];

  Track? get current =>
      (currentIndex >= 0 && currentIndex < queue.length) ? queue[currentIndex] : null;

  Future<void> init() async {
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
    } catch (_) {}
    cachedTracks = await CacheService.load();

    // Надёжное автопролистывание трека по завершении
    player.processingStateStream.listen((procState) {
      if (procState == ProcessingState.completed && !_isAdvancing) {
        _isAdvancing = true;
        next().whenComplete(() {
          Future.delayed(const Duration(milliseconds: 400), () {
            _isAdvancing = false;
          });
        });
      }
      notifyListeners();
    });

    player.playingStream.listen((_) => notifyListeners());
    player.positionStream.listen((_) => notifyListeners());
  }

  Future<void> playQueue(List<Track> tracks, int index) async {
    if (tracks.isEmpty) return;
    queue = List.from(tracks);
    currentIndex = index;
    await _playCurrent();
    notifyListeners();
  }

  Future<void> _playCurrent() async {
    final t = current;
    if (t == null) return;
    isLoadingStream = true;
    notifyListeners();
    try {
      await player.stop();
      if (t.localPath != null && File(t.localPath!).existsSync()) {
        // Передаём tag: MediaItem для островка iQOO / vivo
        await player.setAudioSource(
          AudioSource.file(t.localPath!, tag: t.toMediaItem()),
        );
      } else {
        if (t.id.startsWith('vk_raw:')) {
          final found = await ProxyMusicService.search('${t.author} - ${t.title}');
          if (found.isEmpty) throw Exception('Поток для трека не найден');
          queue[currentIndex] = found.first;
        }
        final active = queue[currentIndex];
        active.streamUrl ??= await ProxyMusicService.resolveAudioStream(active.id);
        // Передаём tag: MediaItem для островка iQOO / vivo
        await player.setAudioSource(
          AudioSource.uri(
            Uri.parse(active.streamUrl!),
            headers: const {
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
            },
            tag: active.toMediaItem(),
          ),
        );
      }
      if (queue.length - currentIndex <= 2) _fetchRelated();
      await player.play();
    } catch (e) {
      t.streamUrl = null;
      showAppSnack('Ошибка воспроизведения: ${e.toString().replaceAll('Exception: ', '')}');
    } finally {
      isLoadingStream = false;
      notifyListeners();
    }
  }

  Future<void> playVkTrack(List<Track> vkList, int index) async {
    await playQueue(vkList, index);
  }

  Future<void> downloadVkTrack(Track target) async {
    if (downloading.contains(target.id)) return;
    downloading.add(target.id);
    notifyListeners();
    try {
      Track resolved = target;
      if (target.id.startsWith('vk_raw:')) {
        final found = await ProxyMusicService.search('${target.author} - ${target.title}');
        if (found.isEmpty) throw Exception('Трек не найден на серверах');
        resolved = found.first;
      }
      await downloadTrack(resolved);
    } catch (e) {
      showAppSnack('Ошибка кэширования: ${e.toString().replaceAll('Exception: ', '')}');
    } finally {
      downloading.remove(target.id);
      notifyListeners();
    }
  }

  Future<void> downloadTrack(Track t) async {
    if (downloading.contains(t.id)) return;
    downloading.add(t.id);
    notifyListeners();
    try {
      final url = t.streamUrl ?? await ProxyMusicService.resolveAudioStream(t.id);
      t.streamUrl = url;
      final saved = await CacheService.download(t, url, (_) {});
      cachedTracks.removeWhere((item) => item.id == saved.id);
      cachedTracks.insert(0, saved);
      await CacheService.save(cachedTracks);
      await SupaService.saveTrack(saved);
      showAppSnack('Трек «${t.title}» сохранён в кэш', isError: false);
    } catch (e) {
      showAppSnack('Ошибка загрузки: ${e.toString().replaceAll('Exception: ', '')}');
    } finally {
      downloading.remove(t.id);
      notifyListeners();
    }
  }

  Future<void> removeCached(Track t) async {
    if (t.localPath != null) {
      final f = File(t.localPath!);
      if (await f.exists()) await f.delete();
    }
    cachedTracks.removeWhere((e) => e.id == t.id);
    await CacheService.save(cachedTracks);
    notifyListeners();
  }

  Future<void> toggle() async {
    if (player.playing) {
      await player.pause();
    } else {
      await player.play();
    }
    notifyListeners();
  }

  Future<void> next() async {
    if (queue.isEmpty) return;
    currentIndex = (isShuffle && queue.length > 1)
        ? Random().nextInt(queue.length)
        : (currentIndex + 1) % queue.length;
    await _playCurrent();
    notifyListeners();
  }

  Future<void> prev() async {
    if (queue.isEmpty) return;
    currentIndex = (currentIndex - 1 + queue.length) % queue.length;
    await _playCurrent();
    notifyListeners();
  }

  Future<void> _fetchRelated() async {
    if (current == null) return;
    try {
      final more = await ProxyMusicService.search('${current!.author} хиты');
      final existingIds = queue.map((e) => e.id).toSet();
      final fresh = more.where((e) => !existingIds.contains(e.id)).take(6);
      queue.addAll(fresh);
      notifyListeners();
    } catch (_) {}
  }
}
// === КОНЕЦ ШАГА 4Б (SERVICES.DART ГОТОВ) ===
