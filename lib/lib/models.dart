// === НАЧАЛО MODELS.DART ===
import 'package:flutter/material.dart';

// Палитра Nothing OS: матовый чёрный, графит, белый и фирменный сигнальный красный
const Color kNothingBg = Color(0xFF0B0B0D);
const Color kNothingCard = Color(0xFF151518);
const Color kNothingCardAlt = Color(0xFF1E1E22);
const Color kNothingRed = Color(0xFFD71921);
const Color kNothingBorder = Color(0x1FFFFFFF);

class Track {
  final String id;
  final String title;
  final String author;
  final String album;
  String coverUrl;
  final String? localPath;
  String? streamUrl;
  final Color glowColor;
  bool isUncensoredOrig;
  final int likesCount;
  final int commentsCount;
  final String lyrics;

  Track({
    required this.id,
    required this.title,
    required this.author,
    this.album = 'Сингл',
    this.coverUrl = '',
    this.localPath,
    this.streamUrl,
    this.glowColor = const Color(0xFFD71921),
    this.isUncensoredOrig = true,
    this.likesCount = 1280,
    this.commentsCount = 64,
    this.lyrics =
        'Ночной город светится огнями,\nМузыка ведёт нас за собой,\nВ наушниках пульсирует бит,\nМы остаёмся сами собой...',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'author': author,
        'album': album,
        'coverUrl': coverUrl,
        'localPath': localPath,
        'streamUrl': streamUrl,
        'glowColor': glowColor.toARGB32(),
        'isUncensoredOrig': isUncensoredOrig,
      };

  factory Track.fromJson(Map<String, dynamic> j) => Track(
        id: j['id']?.toString() ?? '',
        title: j['title']?.toString() ?? 'Без названия',
        author: j['author']?.toString() ?? 'Неизвестен',
        album: j['album']?.toString() ?? 'Сингл',
        coverUrl: j['coverUrl']?.toString() ?? '',
        localPath: j['localPath']?.toString(),
        streamUrl: j['streamUrl']?.toString(),
        glowColor: j['glowColor'] != null
            ? Color(j['glowColor'] as int)
            : const Color(0xFFD71921),
        isUncensoredOrig: j['isUncensoredOrig'] != false,
      );
}

class ArtistProfile {
  final String name;
  final String avatarUrl;
  final String listeners;
  final String followers;
  final Color themeColor;

  const ArtistProfile({
    required this.name,
    required this.avatarUrl,
    required this.listeners,
    required this.followers,
    required this.themeColor,
  });
}

class PlaylistItem {
  final String id;
  final String title;
  final String subtitle;
  final List<String> covers;
  final List<Track> tracks;

  const PlaylistItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.covers,
    required this.tracks,
  });
}

class ChatMessageItem {
  final String sender;
  final String handle;
  final String time;
  final String text;
  final Track attachedTrack;

  const ChatMessageItem({
    required this.sender,
    required this.handle,
    required this.time,
    required this.text,
    required this.attachedTrack,
  });
}

class NothingPresets {
  static const List<Color> coverGlows = [
    Color(0xFFD71921), // Nothing Signal Red
    Color(0xFF7A2828), // Глубокий бордовый
    Color(0xFF5C3A2E), // Тёплый графитово-терракотовый
    Color(0xFF3E3E46), // Холодный титан
    Color(0xFF6B2D3E), // Сливовый неон
  ];

  static final List<Track> initialTracks = [
    Track(
      id: 'init_1',
      title: 'назад в кресты',
      author: 'dabbackwood',
      album: 'Сингл',
      glowColor: const Color(0xFFD71921),
      likesCount: 18420,
      commentsCount: 412,
    ),
    Track(
      id: 'init_2',
      title: 'I Got Love',
      author: 'Miyagi & Эндшпиль',
      album: 'Hajime, Pt. 2',
      glowColor: const Color(0xFF7A2828),
      likesCount: 64200,
      commentsCount: 2310,
    ),
    Track(
      id: 'init_3',
      title: 'Асфальт 8',
      author: 'MACAN',
      album: '12',
      glowColor: const Color(0xFF5C3A2E),
      likesCount: 42150,
      commentsCount: 1120,
    ),
    Track(
      id: 'init_4',
      title: 'Blinding Lights',
      author: 'The Weeknd',
      album: 'After Hours',
      glowColor: const Color(0xFF6B2D3E),
      likesCount: 95800,
      commentsCount: 4890,
    ),
  ];

  static final List<ChatMessageItem> demoChat = [
    ChatMessageItem(
      sender: 'Артём',
      handle: '@tema_beat',
      time: '21:14',
      text: 'Зацени оригинал без цензуры, качает нереально 🔥',
      attachedTrack: initialTracks[0],
    ),
    ChatMessageItem(
      sender: 'Лёха',
      handle: '@lexa_sound',
      time: '21:18',
      text: 'Добавил себе в Микс дня, на наушниках басы топ',
      attachedTrack: initialTracks[2],
    ),
  ];
}
// === КОНЕЦ MODELS.DART ===
