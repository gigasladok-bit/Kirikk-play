// === НАЧАЛО lib/models.dart ===
import 'package:flutter/material.dart';

// ───────────────────────── Палитра Nothing OS ─────────────────────────
const Color kNothingBg = Color(0xFF0B0B0D);
const Color kNothingCard = Color(0xFF151518);
const Color kNothingCardAlt = Color(0xFF1E1E22);
const Color kNothingRed = Color(0xFFD71921);
const Color kNothingBorder = Color(0x1FFFFFFF); // белый 12%

const Color kNothingTextPrimary = Color(0xFFFFFFFF);
const Color kNothingTextSecondary = Color(0xFF9A9AA0);
const Color kNothingTextMuted = Color(0xFF61616A);

// ───────────────────────── Модель трека ─────────────────────────
class Track {
  final String id;
  String title;
  String artist;
  String? url;
  String? coverUrl;
  String? localPath;
  Duration? duration;
  bool isLiked;
  bool isDownloaded;
  bool isOrig;
  String source;
  List<String> tags;

  Track({
    required this.id,
    required this.title,
    required this.artist,
    this.url,
    this.coverUrl,
    this.localPath,
    this.duration,
    this.isLiked = false,
    this.isDownloaded = false,
    this.isOrig = false,
    this.source = 'hitmotop',
    List<String>? tags,
  }) : tags = tags ?? <String>[];

  bool get isPlayable =>
      (url != null && url!.isNotEmpty) ||
      (localPath != null && localPath!.isNotEmpty);

  Track copyWith({
    String? id,
    String? title,
    String? artist,
    String? url,
    String? coverUrl,
    String? localPath,
    Duration? duration,
    bool? isLiked,
    bool? isDownloaded,
    bool? isOrig,
    String? source,
    List<String>? tags,
  }) {
    return Track(
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      url: url ?? this.url,
      coverUrl: coverUrl ?? this.coverUrl,
      localPath: localPath ?? this.localPath,
      duration: duration ?? this.duration,
      isLiked: isLiked ?? this.isLiked,
      isDownloaded: isDownloaded ?? this.isDownloaded,
      isOrig: isOrig ?? this.isOrig,
      source: source ?? this.source,
      tags: tags ?? this.tags,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'artist': artist,
        'url': url,
        'coverUrl': coverUrl,
        'localPath': localPath,
        'durationMs': duration?.inMilliseconds,
        'isLiked': isLiked,
        'isDownloaded': isDownloaded,
        'isOrig': isOrig,
        'source': source,
        'tags': tags,
      };

  factory Track.fromJson(Map<String, dynamic> json) {
    final dynamic durMs = json['durationMs'];
    final dynamic rawTags = json['tags'];
    return Track(
      id: (json['id'] as String?) ?? DateTime.now().microsecondsSinceEpoch.toString(),
      title: (json['title'] as String?) ?? 'Без названия',
      artist: (json['artist'] as String?) ?? 'Неизвестный',
      url: json['url'] as String?,
      coverUrl: json['coverUrl'] as String?,
      localPath: json['localPath'] as String?,
      duration: durMs is int ? Duration(milliseconds: durMs) : null,
      isLiked: (json['isLiked'] as bool?) ?? false,
      isDownloaded: (json['isDownloaded'] as bool?) ?? false,
      isOrig: (json['isOrig'] as bool?) ?? false,
      source: (json['source'] as String?) ?? 'hitmotop',
      tags: rawTags is List ? rawTags.map((dynamic e) => e.toString()).toList() : <String>[],
    );
  }

  @override
  bool operator ==(Object other) => other is Track && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

// ───────────────────────── Модель артиста ─────────────────────────
class ArtistProfile {
  final String id;
  final String name;
  String? imageUrl;
  int listeners;
  int fans;
  bool isSubscribed;
  List<String> topTrackIds;

  ArtistProfile({
    required this.id,
    required this.name,
    this.imageUrl,
    this.listeners = 0,
    this.fans = 0,
    this.isSubscribed = false,
    List<String>? topTrackIds,
  }) : topTrackIds = topTrackIds ?? <String>[];

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'imageUrl': imageUrl,
        'listeners': listeners,
        'fans': fans,
        'isSubscribed': isSubscribed,
        'topTrackIds': topTrackIds,
      };

  factory ArtistProfile.fromJson(Map<String, dynamic> json) {
    final dynamic rawTop = json['topTrackIds'];
    return ArtistProfile(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      imageUrl: json['imageUrl'] as String?,
      listeners: (json['listeners'] as int?) ?? 0,
      fans: (json['fans'] as int?) ?? 0,
      isSubscribed: (json['isSubscribed'] as bool?) ?? false,
      topTrackIds: rawTop is List ? rawTop.map((dynamic e) => e.toString()).toList() : <String>[],
    );
  }
}

// ───────────────────────── Модель плейлиста ─────────────────────────
class PlaylistItem {
  final String id;
  String name;
  String? coverUrl;
  List<Track> tracks;
  bool isVkImported;
  final DateTime createdAt;

  PlaylistItem({
    required this.id,
    required this.name,
    this.coverUrl,
    List<Track>? tracks,
    this.isVkImported = false,
    DateTime? createdAt,
  })  : tracks = tracks ?? <Track>[],
        createdAt = createdAt ?? DateTime.now();

  int get count => tracks.length;

  String? get collageCover {
    if (coverUrl != null && coverUrl!.isNotEmpty) return coverUrl;
    for (final Track t in tracks) {
      if (t.coverUrl != null && t.coverUrl!.isNotEmpty) return t.coverUrl;
    }
    return null;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'coverUrl': coverUrl,
        'tracks': tracks.map((Track t) => t.toJson()).toList(),
        'isVkImported': isVkImported,
        'createdAt': createdAt.toIso8601String(),
      };

  factory PlaylistItem.fromJson(Map<String, dynamic> json) {
    final dynamic rawTracks = json['tracks'];
    final DateTime created;
    final dynamic rawCreated = json['createdAt'];
    if (rawCreated is String) {
      created = DateTime.tryParse(rawCreated) ?? DateTime.now();
    } else {
      created = DateTime.now();
    }
    return PlaylistItem(
      id: (json['id'] as String?) ?? DateTime.now().microsecondsSinceEpoch.toString(),
      name: (json['name'] as String?) ?? 'Плейлист',
      coverUrl: json['coverUrl'] as String?,
      tracks: rawTracks is List
          ? rawTracks
              .whereType<Map<dynamic, dynamic>>()
              .map((Map<dynamic, dynamic> m) => Track.fromJson(Map<String, dynamic>.from(m)))
              .toList()
          : <Track>[],
      isVkImported: (json['isVkImported'] as bool?) ?? false,
      createdAt: created,
    );
  }
}

// ───────────────────────── Модель сообщения чата ─────────────────────────
class ChatMessageItem {
  final String id;
  final String author;
  final String text;
  final DateTime sentAt;
  final Track? attachedTrack;
  final bool isMe;

  ChatMessageItem({
    required this.id,
    required this.author,
    required this.text,
    DateTime? sentAt,
    this.attachedTrack,
    this.isMe = false,
  }) : sentAt = sentAt ?? DateTime.now();

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'author': author,
        'text': text,
        'sentAt': sentAt.toIso8601String(),
        'attachedTrack': attachedTrack?.toJson(),
        'isMe': isMe,
      };

  factory ChatMessageItem.fromJson(Map<String, dynamic> json) {
    final dynamic rawAttached = json['attachedTrack'];
    final dynamic rawSent = json['sentAt'];
    return ChatMessageItem(
      id: (json['id'] as String?) ?? '',
      author: (json['author'] as String?) ?? 'Я',
      text: (json['text'] as String?) ?? '',
      sentAt: rawSent is String ? (DateTime.tryParse(rawSent) ?? DateTime.now()) : DateTime.now(),
      attachedTrack: rawAttached is Map<dynamic, dynamic>
          ? Track.fromJson(Map<String, dynamic>.from(rawAttached))
          : null,
      isMe: (json['isMe'] as bool?) ?? false,
    );
  }
}

// ───────────────────────── Пресеты Nothing OS ─────────────────────────
class NothingPresets {
  NothingPresets._();

  static const List<String> occupations = <String>[
    'Просыпаюсь',
    'В дороге',
    'Гуляю',
    'Работаю',
    'Тренируюсь',
    'Бегаю',
    'Вечеринка',
    'Засыпаю',
  ];

  static const List<String> includeOptions = <String>[
    'Любимое',
    'Незнакомое',
    'Популярное',
  ];

  static const List<String> moods = <String>[
    'Бодрое',
    'Весёлое',
    'Спокойное',
  ];

  static const List<String> chartCategories = <String>[
    'Топ месяца',
    'Русский рэп',
    'Новинки',
    'Фонк и басы',
  ];

  static const List<String> libraryTabs = <String>[
    'Плейлисты',
    'Скачанное',
    'История',
  ];

  static const List<String> mainTabs = <String>[
    'Главная',
    'Поиск',
    'Медиатека',
    'Профиль',
  ];

  // Категории чистки названий ВК от цензуры
  static const List<String> censorshipMarks = <String>[
    '(Clean)',
    '(clean)',
    '(Radio Edit)',
    '(radio edit)',
    '(Цензура)',
    '(цензура)',
    '(Censored)',
    '(censored)',
    '(Edited)',
    '(edited)',
    '[Clean]',
    '[Цензура]',
    '*',
    '✱',
  ];

  // Пресет-набор ключевых слов для фоновых чартов (используется в engine.dart)
  static const Map<String, List<String>> chartKeywords = <String, List<String>>{
    'Топ месяца': <String>['хит', 'популярное', 'топ'],
    'Русский рэп': <String>['русский рэп', 'рэп', 'баттл'],
    'Новинки': <String>['новинки', '2026', 'премьера'],
    'Фонк и басы': <String>['фонк', 'phonk', 'bass', 'бас'],
  };
}
// === КОНЕЦ lib/models.dart ===
