import 'screens.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:audio_session/audio_session.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const Color kBg = Color(0xFF101010);
const Color kCard = Color(0xFF1C1C1E);
const Color kNavBg = Color(0xFF222224);
const Color kAccent = Color(0xFFFFCC00);
const Color kAccentOrange = Color(0xFFFF7A00);

const String kSupabaseUrl = 'https://ysiwwrzopslwjfkxfwif.supabase.co';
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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Supabase.initialize(url: kSupabaseUrl, anonKey: kSupabaseKey);
  } catch (e) {
    debugPrint('SUPA INIT: $e');
  }
  await PrefsService.load();
  await AudioService.instance.init();
  runApp(const KirikkPlayApp());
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
  static const List<String> invidiousMirrors = [
    'https://nadeko.net',
    'https://nerdvpn.de',
    'https://datura.network',
    'https://privacyredirect.com',
  ];

  static const List<String> pipedMirrors = [
    'https://adminforge.de',
    'https://projectsegfau.lt',
  ];

  static const Map<String, String> _headers = {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
    'Accept': 'application/json',
  };

  static Future<List<Track>> search(String query) async {
    final encoded = Uri.encodeQueryComponent(query);

    for (final base in invidiousMirrors) {
      try {
        final uri = Uri.parse('$base/api/v1/search?q=$encoded&type=video');
        final res = await http
            .get(uri, headers: _headers)
            .timeout(const Duration(seconds: 5));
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
                  author: (item['author'] ?? 'Неизвестен')
                      .toString()
                      .replaceAll(' - Topic', '')
                      .trim(),
                  thumbUrl: thumb,
                ));
              }
            }
            if (tracks.isNotEmpty) return tracks;
          }
        }
      } catch (_) {}
    }

    for (final base in pipedMirrors) {
      try {
        final uri = Uri.parse('$base/search?q=$encoded&filter=music_songs');
        final res = await http
            .get(uri, headers: _headers)
            .timeout(const Duration(seconds: 5));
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
      } catch (_) {}
    }

    throw Exception('Не удалось подключиться к серверу музыки, проверьте интернет');
  }

  static Future<String> resolveAudioStream(String videoId) async {
    for (final base in invidiousMirrors) {
      try {
        final uri = Uri.parse('$base/api/v1/videos/$videoId');
        final res = await http
            .get(uri, headers: _headers)
            .timeout(const Duration(seconds: 6));
        if (res.statusCode == 200) {
          final data = jsonDecode(utf8.decode(res.bodyBytes));
          if (data is Map && data['adaptiveFormats'] is List) {
            final formats = data['adaptiveFormats'] as List;
            Map? bestAudio;
            int bestBitrate = -1;
            for (final f in formats) {
              if (f is Map) {
                final type = f['type']?.toString() ?? '';
                if (type.startsWith('audio/')) {
                  final br = int.tryParse(f['bitrate']?.toString() ?? '0') ?? 0;
                  if (br > bestBitrate) {
                    bestBitrate = br;
                    bestAudio = f;
                  }
                }
              }
            }
            if (bestAudio != null && bestAudio['url'] != null) {
              String rawUrl = bestAudio['url'].toString();
              if (rawUrl.startsWith('/')) {
                rawUrl = '$base$rawUrl';
              }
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
      } catch (_) {}
    }

    for (final base in pipedMirrors) {
      try {
        final uri = Uri.parse('$base/streams/$videoId');
        final res = await http
            .get(uri, headers: _headers)
            .timeout(const Duration(seconds: 6));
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
      } catch (_) {}
    }

    throw Exception('Зеркала не вернули аудиопоток для этого трека');
  }
}

class PrefsService {
  static List<String> searchHistory = [];
  static List<String> likedTracksJson = [];

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    searchHistory = p.getStringList('searchHistory') ?? [];
    likedTracksJson = p.getStringList('likedTracks') ?? [];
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
