import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../ai.dart';
import '../native.dart';
import '../state.dart';
import '../theme.dart';

/// Qué suena, qué has escuchado y recomendaciones del Coach.
class MusicScreen extends StatefulWidget {
  const MusicScreen({super.key, required this.state});
  final AppState state;

  @override
  State<MusicScreen> createState() => _MusicScreenState();
}

class _MusicScreenState extends State<MusicScreen> with WidgetsBindingObserver {
  bool access = false;
  Map<String, dynamic> now = {};
  List<Map<String, dynamic>> log = [];
  List<Map<String, dynamic>> recs = [];
  bool busy = false;
  String? error;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    timer = Timer.periodic(const Duration(seconds: 3), (_) => _load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final a = await Native.musicAccess();
    final n = await Native.musicNow();
    final l = await Native.musicLog();
    if (!mounted) return;
    setState(() {
      access = a;
      now = n;
      log = l;
    });
  }

  Future<void> _recommend() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.state.refreshMusic();
      final raw = await Ai.ask(
        widget.state.profile,
        [
          {
            'role': 'user',
            'text': 'Recomiéndame 8 canciones para mi próximo entrenamiento, '
                'según mi ánimo de hoy y lo que he escuchado. '
                'No repitas las que ya escuché completas. '
                'Responde solo con un JSON: '
                '{"canciones":[{"titulo":"","artista":"","motivo":"frase corta"}]}'
          }
        ],
        extra: widget.state.summary(),
        json: true,
      );
      final parsed =
          jsonDecode(raw.substring(raw.indexOf('{'), raw.lastIndexOf('}') + 1));
      recs = [
        for (final c in (parsed['canciones'] as List))
          if (c is Map) Map<String, dynamic>.from(c)
      ];
    } on AiError catch (e) {
      error = e.message;
    } catch (_) {
      error = 'No pude leer las recomendaciones. Intenta otra vez.';
    }
    if (mounted) setState(() => busy = false);
  }

  String get _title => '${now['t'] ?? ''}'.isEmpty ? 'Nada sonando' : '${now['t']}';
  String get _artist => '${now['a'] ?? ''}';

  Widget _media(IconData icon, String action) => IconButton(
        iconSize: 32,
        color: red,
        onPressed: () => Native.music(action),
        icon: Icon(icon),
      );

  @override
  Widget build(BuildContext context) {
    final skips = log.where((e) => e['ev'] == 'salto').length;
    final repeats = log.where((e) => e['ev'] == 'repite').length;
    return HoloBackground(
      child: Scaffold(
        appBar: AppBar(backgroundColor: Colors.transparent),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          if (!access)
            NeonPanel(
              title: 'PERMISO',
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                        'Para ver qué suena en YouTube Music, activa el acceso a notificaciones de Level Up. '
                        'Solo lee la canción actual; no ve tus mensajes ni tu cuenta.',
                        style: TextStyle(color: muted)),
                    const SizedBox(height: 10),
                    const Text(
                        'Si Android no te deja activarlo: Permitir ajustes restringidos '
                        '(menú ⋮ de la pantalla Información de la app), y vuelve a intentar.',
                        style: TextStyle(color: muted, fontSize: 12)),
                    const SizedBox(height: 12),
                    FilledButton(
                        onPressed: Native.openAccess,
                        child: const Text('Activar acceso')),
                    const SizedBox(height: 6),
                    OutlinedButton(
                        onPressed: Native.openAppSettings,
                        child: const Text('Información de la app')),
                  ]),
            ),
          if (access)
            NeonPanel(
              title: 'SONANDO',
              child: Column(children: [
                Text(_title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w800)),
                if (_artist.isNotEmpty)
                  Text(_artist, style: const TextStyle(color: muted)),
                const SizedBox(height: 6),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  _media(Icons.skip_previous, 'anterior'),
                  _media(now['p'] == true ? Icons.pause_circle : Icons.play_circle,
                      'play'),
                  _media(Icons.skip_next, 'siguiente'),
                ]),
              ]),
            ),
          const SizedBox(height: 14),
          NeonPanel(
            title: 'TU REGISTRO',
            child: Text(
                log.isEmpty
                    ? 'Todavía no hay canciones registradas. Pon música y vuelve.'
                    : '${log.length} canciones registradas · $skips saltadas · $repeats repetidas',
                style: const TextStyle(color: muted)),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
              onPressed: busy || !widget.state.aiActive ? null : _recommend,
              icon: busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.auto_awesome),
              label: Text(widget.state.aiActive
                  ? 'Recomiéndame música'
                  : 'Activa la IA primero')),
          if (error != null)
            Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(error!, style: const TextStyle(color: red))),
          for (final c in recs)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: NeonPanel(
                title: '${c['artista']}',
                child: Row(children: [
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${c['titulo']}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 16)),
                          if ('${c['motivo'] ?? ''}'.isNotEmpty)
                            Text('${c['motivo']}',
                                style: const TextStyle(
                                    color: muted, fontSize: 12)),
                        ]),
                  ),
                  IconButton(
                    tooltip: 'Buscar en YouTube Music',
                    color: red,
                    icon: const Icon(Icons.search),
                    onPressed: () => Native.open(
                        'https://music.youtube.com/search?q=${Uri.encodeQueryComponent('${c['titulo']} ${c['artista']}')}'),
                  ),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}
