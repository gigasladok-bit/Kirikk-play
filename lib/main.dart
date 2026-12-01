import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:audio_session/audio_session.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

const Color kBg = Color(0xFF101010);
const Color kCard = Color(0xFF1C1C1E);
const Color kMiniPlayer = Color(0xFF222224);
const Color kAccent = Color(0xFFFFCC00);
const Color kAccentOrange = Color(0xFFFF7A00);

const String kSupabaseUrl = 'https://supabase.co';
const String kSupabaseKey = 'sb_publishable_Yf-AIZ7tSuMLQkDPBdIpHw_kZf71mph';

final YoutubeExplode yt = YoutubeExplode();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: kSupabaseUrl, anonKey: kSupabaseKey);
  await PrefsService.load();
  await CacheService.init();
  await AudioService.instance.init();
  runApp(const KirikkPlayApp());
}

class KirikkPlayApp extends StatelessWidget {
  const KirikkPlayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kirikk Play',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: kBg,
        primaryColor: kAccent,
        colorScheme: const ColorScheme.dark(
          primary: kAccent,
          secondary: kAccentOrange,
          surface: kCard,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: kBg,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: kCard,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      home: const MainShell(),
    );
  }
}

class Track {
  final String id;
  final String title;
  final String author;
  final String? localPath;
  String? streamUrl;

  Track({
    required this.id,
    required this.title,
    required this.author,
    this.localPath,
    this.streamUrl,
  });

  String get thumbnail => 'https://youtube.com';

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'author': author,
        'localPath': localPath,
      };

  factory Track.fromJson(Map<String, dynamic> j) => Track(
        id: j['id'] as String,
        title: (j['title'] as String?) ?? 'Без названия',
        author: (j['author'] as String?) ?? 'Неизвестный артист',
        localPath: j['localPath'] as String?,
      );
}

class PrefsService {
  static bool isDev = false;
  static String nickname = 'Kirikk';
  static int fontStyle = 0;
  static int colorStyle = 0;
  static int stickerStyle = 0;
  static bool uncensored = true;
  static String waveMood = 'Любое';
  static String waveLang = 'Всё';
  static List<String> searchHistory = [];
  static List<String> likedArtists = [];

  static const List<String> stickers = ['👑', '⚡', '🔥', '💎', '👾', '🎧'];

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    isDev = p.getBool('isDev') ?? false;
    nickname = p.getString('nickname') ?? 'Kirikk';
    fontStyle = p.getInt('fontStyle') ?? 0;
    colorStyle = p.getInt('colorStyle') ?? 0;
    stickerStyle = p.getInt('stickerStyle') ?? 0;
    uncensored = p.getBool('uncensored') ?? true;
    waveMood = p.getString('waveMood') ?? 'Любое';
    waveLang = p.getString('waveLang') ?? 'Всё';
    searchHistory = p.getStringList('searchHistory') ?? [];
    likedArtists = p.getStringList('likedArtists') ?? [];
  }

  static Future<void> saveDev(bool v) async {
    isDev = v;
    final p = await SharedPreferences.getInstance();
    await p.setBool('isDev', v);
  }

  static Future<void> saveProfile({
    String? name,
    int? f,
    int? c,
    int? s,
  }) async {
    final p = await SharedPreferences.getInstance();
    if (name != null) {
      nickname = name.isEmpty ? 'Kirikk' : name;
      await p.setString('nickname', nickname);
    }
    if (f != null) {
      fontStyle = f;
      await p.setInt('fontStyle', f);
    }
    if (c != null) {
      colorStyle = c;
      await p.setInt('colorStyle', c);
    }
    if (s != null) {
      stickerStyle = s;
      await p.setInt('stickerStyle', s);
    }
  }

  static Future<void> saveSettings() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('uncensored', uncensored);
    await p.setString('waveMood', waveMood);
    await p.setString('waveLang', waveLang);
    await p.setStringList('likedArtists', likedArtists);
  }

  static Future<void> addHistory(String q) async {
    if (q.trim().isEmpty) return;
    searchHistory.remove(q.trim());
    searchHistory.insert(0, q.trim());
    if (searchHistory.length > 12) searchHistory.removeLast();
    final p = await SharedPreferences.getInstance();
    await p.setStringList('searchHistory', searchHistory);
  }

  static Future<void> clearHistory() async {
    searchHistory.clear();
    final p = await SharedPreferences.getInstance();
    await p.remove('searchHistory');
  }

  static TextStyle getNicknameStyle({double size = 20}) {
    Color textColor = Colors.white;
    if (isDev) {
      switch (colorStyle) {
        case 0:
          textColor = kAccent;
          break;
        case 1:
          textColor = const Color(0xFF1DB954);
          break;
        case 2:
          textColor = const Color(0xFF00E5FF);
          break;
        case 3:
          textColor = const Color(0xFFFF3B30);
          break;
        default:
          textColor = kAccent;
      }
    }
    switch (isDev ? fontStyle : 0) {
      case 1:
        return TextStyle(
          fontFamily: 'monospace',
          fontWeight: FontWeight.bold,
          fontSize: size,
          color: textColor,
        );
      case 2:
        return TextStyle(
          fontFamily: 'serif',
          fontWeight: FontWeight.w900,
          fontSize: size,
          color: textColor,
        );
      case 3:
        return TextStyle(
          fontStyle: FontStyle.italic,
          fontWeight: FontWeight.bold,
          fontSize: size,
          color: textColor,
        );
      case 4:
        return TextStyle(
          letterSpacing: 3.0,
          fontWeight: FontWeight.w800,
          fontSize: size,
          color: textColor,
        );
      default:
        return TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: size,
          color: textColor,
        );
    }
  }
}

class CacheService {
  static List<Track> cached = [];
  static List<Track> liked = [];
  static List<Track> recent = [];
  static final Set<String> downloading = {};

  static Future<void> init() async {
    final p = await SharedPreferences.getInstance();
    cached = _decodeList(p.getString('cached_tracks'))
        .where((t) => t.localPath != null && File(t.localPath!).existsSync())
        .toList();
    liked = _decodeList(p.getString('liked_tracks'));
    recent = _decodeList(p.getString('recent_tracks'));
  }

  static List<Track> _decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list.map((e) => Track.fromJson(Map<String, dynamic>.from(e))).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> _persist() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('cached_tracks', jsonEncode(cached.map((e) => e.toJson()).toList()));
    await p.setString('liked_tracks', jsonEncode(liked.map((e) => e.toJson()).toList()));
    await p.setString('recent_tracks', jsonEncode(recent.map((e) => e.toJson()).toList()));
  }

  static Future<void> addRecent(Track t) async {
    recent.removeWhere((e) => e.id == t.id);
    recent.insert(0, t);
    if (recent.length > 15) recent.removeLast();
    await _persist();
  }

  static Future<void> toggleLike(Track t) async {
    final idx = liked.indexWhere((e) => e.id == t.id);
    if (idx >= 0) {
      liked.removeAt(idx);
    } else {
      liked.insert(0, t);
      if (!PrefsService.likedArtists.contains(t.author)) {
        PrefsService.likedArtists.add(t.author);
        await PrefsService.saveSettings();
      }
    }
    await _persist();
  }

  static bool isLiked(String id) => liked.any((e) => e.id == id);
  static bool isCached(String id) => cached.any((e) => e.id == id);

  static Future<void> download(Track t, {VoidCallback? onUpdate}) async {
    if (downloading.contains(t.id) || isCached(t.id)) return;
    downloading.add(t.id);
    onUpdate?.call();
    try {
      final manifest = await yt.videos.streamsClient.getManifest(t.id);
      final streamInfo = manifest.audioOnly.withHighestBitrate();
      final stream = yt.videos.streamsClient.get(streamInfo);
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/kp_${t.id}.m4a');
      final sink = file.openWrite();
      await stream.pipe(sink);
      await sink.flush();
      await sink.close();

      final saved = Track(id: t.id, title: t.title, author: t.author, localPath: file.path);
      cached.insert(0, saved);
      await _persist();
      await SupaService.saveTrack(saved);
    } finally {
      downloading.remove(t.id);
      onUpdate?.call();
    }
  }

  static Future<void> removeCached(Track t) async {
    if (t.localPath != null) {
      final f = File(t.localPath!);
