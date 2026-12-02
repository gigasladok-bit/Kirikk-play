import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'main.dart';

class PlayerSheet extends StatelessWidget {
  const PlayerSheet({super.key});
  @override
  Widget build(BuildContext context) {
    final a = AudioService.instance;
    final t = a.current;
    if (t == null) return const SizedBox.shrink();
    final pos = a.player.position;
    final dur = a.player.duration ?? const Duration(seconds: 1);
    final maxMs = dur.inMilliseconds > 0 ? dur.inMilliseconds.toDouble() : 1.0;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            const Spacer(),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: CachedNetworkImage(imageUrl: t.thumbnail, width: 280, height: 280, fit: BoxFit.cover),
            ),
            const Spacer(),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                      Text(t.author, style: const TextStyle(color: kAccent)),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(PrefsService.isLiked(t) ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: kAccent, size: 28),
                  onPressed: () async {
                    await PrefsService.toggleLike(t);
                    a.notifyListeners();
                  },
                ),
              ],
            ),
            Slider(
              value: pos.inMilliseconds.clamp(0, dur.inMilliseconds).toDouble(),
              max: maxMs,
              activeColor: kAccent,
              onChanged: (v) => a.player.seek(Duration(milliseconds: v.toInt())),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(icon: const Icon(Icons.skip_previous_rounded, size: 40), onPressed: a.prev),
                CircleAvatar(
                  radius: 34,
                  backgroundColor: kAccent,
                  child: IconButton(icon: Icon(a.player.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.black, size: 38), onPressed: a.toggle),
                ),
                IconButton(icon: const Icon(Icons.skip_next_rounded, size: 40), onPressed: a.next),
              ],
            ),
            const Spacer(),
          ],
        ),
      ),
    );
  }
}

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final emailC = TextEditingController(), passC = TextEditingController(), impC = TextEditingController();
  String status = '';

  @override
  Widget build(BuildContext context) {
    final u = SupaService.user;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(u?.email ?? 'Профиль (Supabase)', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          if (u == null) ...[
            TextField(controller: emailC, decoration: const InputDecoration(filled: true, fillColor: kCard, hintText: 'Email')),
            const SizedBox(height: 8),
            TextField(controller: passC, obscureText: true, decoration: const InputDecoration(filled: true, fillColor: kCard, hintText: 'Пароль')),
            const SizedBox(height: 8),
            Row(
              children: [
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: kAccent, foregroundColor: Colors.black),
                  onPressed: () async {
                    try {
                      await SupaService.c.auth.signInWithPassword(email: emailC.text.trim(), password: passC.text.trim());
                      setState(() {});
                    } catch (e) {
                      setState(() => status = '$e');
                    }
                  },
                  child: const Text('Войти'),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () async {
                    try {
                      await SupaService.c.auth.signUp(email: emailC.text.trim(), password: passC.text.trim());
                      setState(() {});
                    } catch (e) {
                      setState(() => status = '$e');
                    }
                  },
                  child: const Text('Регистрация'),
                ),
              ],
            ),
          ] else
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: kAccent, foregroundColor: Colors.black),
              onPressed: () async {
                setState(() => status = 'Загрузка из облака...');
                final list = await SupaService.loadTracks();
                for (final t in list) {
                  await AudioService.instance.downloadTrack(t);
                }
                setState(() => status = 'Готово!');
              },
              child: const Text('Восстановить кэш из облака'),
            ),
          const Divider(height: 28),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: kAccent, foregroundColor: Colors.black, minimumSize: const Size.fromHeight(46)),
            onPressed: () async {
              final res = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const VkImporter()));
              if (res != null && res.isNotEmpty) impC.text = res;
            },
            icon: const Icon(Icons.login_rounded),
            label: const Text('Забрать музыку из ВК'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              final f = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['txt', 'csv']);
              if (f != null && f.files.single.path != null) {
                impC.text = await File(f.files.single.path!).readAsString();
                setState(() {});
              }
            },
            icon: const Icon(Icons.folder_open),
            label: const Text('Загрузить .txt / .csv'),
          ),
          const SizedBox(height: 8),
          TextField(controller: impC, maxLines: 4, decoration: const InputDecoration(filled: true, fillColor: kCard, hintText: 'Исполнитель - Название...')),
          const SizedBox(height: 8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: kAccentOrange, foregroundColor: Colors.black, minimumSize: const Size.fromHeight(46)),
            onPressed: () async {
              final lines = impC.text.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
              for (int i = 0; i < lines.length; i++) {
                setState(() => status = 'Скачано $i из ${lines.length}');
                final found = await yt.search.search('${lines[i]} Explicit OR Original');
                if (found.isNotEmpty) {
                  final v = found.first;
                  await AudioService.instance.downloadTrack(Track(id: v.id.value, title: v.title, author: v.author.replaceAll(' - Topic', '').trim()));
                }
              }
              setState(() => status = 'Импорт завершён!');
            },
            child: const Text('Скачать всё в кэш'),
          ),
          if (status.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(status, style: const TextStyle(color: kAccent))),
        ],
      ),
    );
  }
}

class VkImporter extends StatefulWidget {
  const VkImporter({super.key});
  @override
  State<VkImporter> createState() => _VkImporterState();
}

class _VkImporterState extends State<VkImporter> {
  late final WebViewController wc;
  @override
  void initState() {
    super.initState();
    wc = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent('Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 Chrome/120.0.0.0 Mobile Safari/537.36')
      ..loadRequest(Uri.parse('https://vk.com'));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Войдите в ВК', style: TextStyle(fontSize: 15)),
        actions: [
          TextButton(
            onPressed: () async {
              final raw = await wc.runJavaScriptReturningResult("Array.from(document.querySelectorAll('.audio_row,.AudioRow')).map(r=>(r.querySelector('.audio_row__performers,.ai_artist')?.innerText||'')+' - '+(r.querySelector('.audio_row__title_inner,.ai_title')?.innerText||'')).filter(s=>s.length>5).join('\\n')");
              var t = raw.toString();
              if (t.startsWith('"')) t = t.substring(1, t.length - 1).replaceAll(r'\n', '\n');
              if (mounted) Navigator.pop(context, t);
            },
            child: const Text('Забрать', style: TextStyle(color: kAccent, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: WebViewWidget(controller: wc),
    );
  }
}
// END
