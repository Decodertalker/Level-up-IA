import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

const red = Color(0xFFD12B38);
const red2 = Color(0xFF8C1622);
const ink = Color(0xFFEFE6D4);
const muted = Color(0xFFA39A8C);
const track = Color(0xFF1B1B1F);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  Phone.init();
  runApp(MaterialApp(
    title: 'Level Up',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: Colors.black,
      colorScheme: const ColorScheme.dark(
          primary: red, onPrimary: Colors.white, secondary: red2),
    ),
    home: const Home(),
  ));
}

String today() => DateTime.now().toIso8601String().substring(0, 10);

/// Conexión con la app del teléfono.
class Phone {
  static const _ch = MethodChannel('levelup/reloj');
  static final estado = ValueNotifier<Map<String, dynamic>?>(null);
  static final respuesta = ValueNotifier<String?>(null);
  static final conectado = ValueNotifier<bool>(true);
  static final musica = ValueNotifier<Map<String, dynamic>>({});

  static Map<String, dynamic>? _parse(String? s) {
    if (s == null) return null;
    try {
      return Map<String, dynamic>.from(jsonDecode(s) as Map);
    } catch (_) {
      return null;
    }
  }

  static void init() {
    _ch.setMethodCallHandler((call) async {
      final s = call.arguments as String?;
      if (call.method == 'estado') {
        conectado.value = true;
        estado.value = _parse(s);
      } else if (call.method == 'musica') {
        musica.value = _parse(s) ?? {};
      } else if (call.method == 'respuesta') {
        respuesta.value = '${_parse(s)?['texto'] ?? ''}';
      }
    });
    _ch.invokeMethod<String>('ultimo').then((s) {
      estado.value ??= _parse(s);
    }).catchError((_) {});
    pedir();
  }

  static Future<bool> enviar(Map<String, dynamic> m) async {
    try {
      final ok = await _ch.invokeMethod<bool>('enviar', jsonEncode(m)) ?? false;
      conectado.value = ok;
      return ok;
    } catch (_) {
      conectado.value = false;
      return false;
    }
  }

  static Future<bool> pedir() => enviar({'t': 'estado'});

  /// Dictado por voz. Devuelve null si no se entendió nada.
  static Future<String?> voz() async {
    try {
      return await _ch.invokeMethod<String>('voz');
    } on PlatformException {
      rethrow;
    }
  }

  static Map<String, dynamic>? copia() {
    final e = estado.value;
    return e == null ? null : Map<String, dynamic>.from(jsonDecode(jsonEncode(e)) as Map);
  }
}

/// Pantalla redonda: anillo y contenido centrado.
class WatchPage extends StatelessWidget {
  const WatchPage(
      {super.key, required this.children, this.progress = 1, this.ring = red});
  final List<Widget> children;
  final double progress;
  final Color ring;

  @override
  Widget build(BuildContext context) {
    final side = MediaQuery.of(context).size.shortestSide;
    return Scaffold(
      body: Stack(fit: StackFit.expand, children: [
        Padding(
          padding: const EdgeInsets.all(4),
          child: CircularProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              strokeWidth: 5,
              color: ring,
              backgroundColor: track),
        ),
        Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
                horizontal: side * 0.14, vertical: side * 0.14),
            child: Column(mainAxisSize: MainAxisSize.min, children: children),
          ),
        ),
      ]),
    );
  }
}

Widget label(String text,
        {double size = 13, Color color = ink, bool bold = false}) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(text,
          textAlign: TextAlign.center,
          style: TextStyle(
              fontSize: size,
              color: color,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w500)),
    );

void go(BuildContext context, Widget page) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

Widget pill(String text, VoidCallback? onTap, {bool ghost = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: SizedBox(
        width: double.infinity,
        child: ghost
            ? OutlinedButton(onPressed: onTap, child: Text(text, textAlign: TextAlign.center))
            : FilledButton(onPressed: onTap, child: Text(text, textAlign: TextAlign.center)),
      ),
    );

/// Dictado: abre la voz del reloj y devuelve el texto.
Future<String?> dictar(BuildContext context) async {
  try {
    return await Phone.voz();
  } on PlatformException {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Este reloj no tiene dictado por voz')));
    }
    return null;
  }
}

// ---------------------------------------------------------------- Inicio

class Home extends StatelessWidget {
  const Home({super.key});

  Widget tile(BuildContext context, IconData icon, String text, VoidCallback onTap,
          {bool badge = false}) =>
      Expanded(
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0x0AFFFFFF),
                border: Border.all(color: badge ? red : const Color(0x1FFFFFFF)),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(children: [
                Icon(icon, color: red, size: 22),
                const SizedBox(height: 4),
                Text(text, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Map<String, dynamic>?>(
        valueListenable: Phone.estado,
        builder: (context, e, _) => WatchPage(children: [
          label('COACH', size: 15, color: red, bold: true),
          ValueListenableBuilder<bool>(
            valueListenable: Phone.conectado,
            builder: (_, ok, __) => GestureDetector(
              onTap: Phone.pedir,
              child: label(ok ? 'Teléfono conectado' : 'Sin teléfono · toca',
                  size: 10, color: ok ? muted : red),
            ),
          ),
          Row(children: [
            tile(context, Icons.fitness_center, 'Entreno', () => go(context, const Workout())),
            tile(context, Icons.mic, 'Hablar', () => go(context, const Talk())),
          ]),
          Row(children: [
            tile(context, Icons.music_note, 'Música', () => go(context, const Music())),
            tile(context, Icons.chat_bubble_outline, 'Consultas',
                () => go(context, const Consult()),
                badge: e?['ask'] != null),
          ]),
        ]),
      );
}

// ---------------------------------------------------------------- Entreno

class Workout extends StatefulWidget {
  const Workout({super.key});
  @override
  State<Workout> createState() => _WorkoutState();
}

class _WorkoutState extends State<Workout> {
  DateTime? restEnd;
  int restTotal = 60;
  String restNext = '';
  Timer? timer;
  final watch = Stopwatch()..start();

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    Phone.pedir();
    timer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!mounted) return;
      if (restEnd != null && !DateTime.now().isBefore(restEnd!)) {
        HapticFeedback.vibrate();
        restEnd = null;
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    WakelockPlus.disable();
    super.dispose();
  }

  String get elapsed {
    final t = watch.elapsed;
    return '${t.inMinutes}:${(t.inSeconds % 60).toString().padLeft(2, '0')}';
  }

  List<Map<String, dynamic>> exercises(Map<String, dynamic>? e) => [
        for (final x in (e?['ej'] as List? ?? const []))
          Map<String, dynamic>.from(x as Map)
      ];

  int currentOf(List<Map<String, dynamic>> l) {
    for (var i = 0; i < l.length; i++) {
      if ((l[i]['h'] as int) < (l[i]['s'] as int)) return i;
    }
    return -1;
  }

  String nextText(List<Map<String, dynamic>> l, int cur) {
    final x = l[cur];
    if ((x['h'] as int) + 1 < (x['s'] as int)) {
      return 'Sigue: serie ${(x['h'] as int) + 2}';
    }
    return cur + 1 < l.length ? 'Sigue: ${l[cur + 1]['n']}' : 'Última serie';
  }

  void _mark(bool whole) {
    HapticFeedback.mediumImpact();
    final e = Phone.copia();
    if (e == null) return;
    final l = exercises(e);
    final cur = currentOf(l);
    if (cur < 0) return;
    final x = (e['ej'] as List)[cur] as Map;
    final rest = x['d'] as int;
    x['h'] = whole ? x['s'] : (x['h'] as int) + 1;
    Phone.estado.value = e;
    Phone.enviar({'t': whole ? 'ejercicio' : 'serie'});
    final after = exercises(e);
    final next = currentOf(after);
    if (next >= 0) {
      restTotal = rest.clamp(10, 600);
      restEnd = DateTime.now().add(Duration(seconds: restTotal));
      restNext = after[next]['n'] == l[cur]['n']
          ? 'Sigue: serie ${(after[next]['h'] as int) + 1}'
          : 'Sigue: ${after[next]['n']}';
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<Map<String, dynamic>?>(
        valueListenable: Phone.estado,
        builder: (context, e, _) {
          final l = exercises(e);
          if (e == null || e['fecha'] != today() || (e['descanso'] == true) || l.isEmpty) {
            final rest = e != null && e['fecha'] == today() && e['descanso'] == true;
            return WatchPage(children: [
              label(rest ? 'DESCANSO' : 'SIN RUTINA', color: red, bold: true),
              label(rest ? 'Hoy no toca gym. Descansa e hidrátate.'
                  : 'Abre Level Up en el teléfono para generar el plan de hoy.', size: 12),
              pill('Actualizar', Phone.pedir, ghost: true),
            ]);
          }
          final cur = currentOf(l);
          final totalSets = l.fold<int>(0, (a, x) => a + (x['s'] as int));
          final doneSets = l.fold<int>(0, (a, x) => a + (x['h'] as int));
          if (cur < 0) {
            watch.stop();
            return WatchPage(children: [
              label('¡Misión cumplida!', size: 17, bold: true),
              label('Tiempo: $elapsed', color: red, bold: true),
              label('${l.length} ejercicios · $totalSets series', color: muted),
              pill('Terminar', () => Navigator.pop(context)),
            ]);
          }
          if (restEnd != null) {
            final left = (restEnd!.difference(DateTime.now()).inMilliseconds / 1000)
                .ceil().clamp(0, restTotal);
            return WatchPage(progress: left / restTotal, children: [
              label('DESCANSO', color: red, bold: true),
              label('$left', size: 48, bold: true),
              label(restNext, size: 12, color: muted),
              pill('Saltar', () => setState(() => restEnd = null), ghost: true),
            ]);
          }
          final x = l[cur];
          return WatchPage(progress: doneSets / totalSets, children: [
            label(elapsed, size: 11, color: red, bold: true),
            label('${x['n']}', size: 15, bold: true),
            label('Serie ${(x['h'] as int) + 1} de ${x['s']} · ${x['r']} reps', size: 12, color: muted),
            pill('Serie hecha', () => _mark(false)),
            pill('Ejercicio listo', () => _mark(true), ghost: true),
            label(nextText(l, cur), size: 11, color: muted),
          ]);
        },
      );
}

// ---------------------------------------------------------------- Hablar

class Talk extends StatefulWidget {
  const Talk({super.key});
  @override
  State<Talk> createState() => _TalkState();
}

class _TalkState extends State<Talk> {
  String? said;
  String? reply;
  bool thinking = false;
  Timer? timeout;

  @override
  void initState() {
    super.initState();
    Phone.respuesta.value = null;
    Phone.respuesta.addListener(_onReply);
    WidgetsBinding.instance.addPostFrameCallback((_) => _listen());
  }

  @override
  void dispose() {
    Phone.respuesta.removeListener(_onReply);
    timeout?.cancel();
    super.dispose();
  }

  void _onReply() {
    final r = Phone.respuesta.value;
    if (r == null || !mounted) return;
    timeout?.cancel();
    setState(() {
      reply = r;
      thinking = false;
    });
  }

  Future<void> _listen() async {
    final text = await dictar(context);
    if (!mounted) return;
    if (text == null || text.trim().isEmpty) {
      setState(() => said = null);
      return;
    }
    Phone.respuesta.value = null;
    setState(() {
      said = text;
      reply = null;
      thinking = true;
    });
    final ok = await Phone.enviar({'t': 'voz', 'texto': text});
    if (!mounted) return;
    if (!ok) {
      setState(() {
        thinking = false;
        reply = 'No encuentro el teléfono. Revisa el Bluetooth.';
      });
      return;
    }
    timeout = Timer(const Duration(seconds: 60), () {
      if (mounted && thinking) {
        setState(() {
          thinking = false;
          reply = 'El Coach no respondió. Intenta otra vez.';
        });
      }
    });
  }

  Widget bubble(String t, {bool coach = false}) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0x0DFFFFFF),
          border: Border.all(color: coach ? const Color(0x66D12B38) : const Color(0x1CFFFFFF)),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(t, style: const TextStyle(fontSize: 12, height: 1.3)),
      );

  @override
  Widget build(BuildContext context) => WatchPage(children: [
        label('COACH', color: red, bold: true),
        if (said == null) label('No te escuché.', size: 12, color: muted),
        if (said != null) bubble(said!),
        if (thinking) label('Pensando…', size: 12, color: muted),
        if (reply != null) bubble(reply!, coach: true),
        pill('Hablar otra vez', _listen),
        pill('Volver', () => Navigator.pop(context), ghost: true),
      ]);
}

// ---------------------------------------------------------------- Música

class Music extends StatefulWidget {
  const Music({super.key});
  @override
  State<Music> createState() => _MusicState();
}

class _MusicState extends State<Music> {
  @override
  void initState() {
    super.initState();
    Phone.enviar({'t': 'musica_estado'});
  }

  Widget btn(IconData icon, String action, {bool main = false}) => Padding(
        padding: const EdgeInsets.all(3),
        child: IconButton.filled(
          style: IconButton.styleFrom(
            backgroundColor: main ? red : const Color(0x14FFFFFF),
            minimumSize: Size(main ? 52 : 42, main ? 52 : 42),
          ),
          onPressed: () {
            HapticFeedback.selectionClick();
            Phone.enviar({'t': 'musica', 'a': action});
          },
          icon: Icon(icon, color: Colors.white),
        ),
      );

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Map<String, dynamic>>(
        valueListenable: Phone.musica,
        builder: (context, m, _) {
          final title = '${m['t'] ?? ''}';
          return WatchPage(children: [
            label('MÚSICA', color: red, bold: true),
            Text(title.isEmpty ? 'Nada sonando' : title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            if ('${m['a'] ?? ''}'.isNotEmpty)
              label('${m['a']}', size: 11, color: muted),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              btn(Icons.skip_previous, 'anterior'),
              btn(m['p'] == true ? Icons.pause : Icons.play_arrow, 'play', main: true),
              btn(Icons.skip_next, 'siguiente'),
            ]),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              btn(Icons.volume_down, 'vol-'),
              btn(Icons.volume_up, 'vol+'),
            ]),
          ]);
        },
      );
}

// ---------------------------------------------------------------- Consultas

class Consult extends StatelessWidget {
  const Consult({super.key});

  Future<void> _send(BuildContext context, Map<String, dynamic> ask,
      String action, String text) async {
    final e = Phone.copia();
    final fecha = '${e?['fecha'] ?? today()}';
    await Phone.enviar({
      't': 'consulta',
      'id': ask['id'],
      'fecha': fecha,
      'accion': action,
      'texto': text,
    });
    if (e != null) {
      e.remove('ask');
      Phone.estado.value = e;
    }
    if (context.mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<Map<String, dynamic>?>(
        valueListenable: Phone.estado,
        builder: (context, e, _) {
          final ask = e?['ask'] as Map?;
          if (ask == null) {
            return WatchPage(children: [
              label('CONSULTAS', color: red, bold: true),
              label('No hay preguntas pendientes.', size: 12, color: muted),
              pill('Actualizar', Phone.pedir, ghost: true),
              pill('Volver', () => Navigator.pop(context), ghost: true),
            ]);
          }
          final a = Map<String, dynamic>.from(ask);
          return WatchPage(children: [
            label('CONSULTA', color: red, bold: true),
            label('${a['q']}', size: 14, bold: true),
            for (final o in (a['op'] as List? ?? const []))
              pill('$o', () => _send(context, a, '$o', ''), ghost: true),
            if (a['voz'] == true)
              pill('Responder con voz', () async {
                final t = await dictar(context);
                if (t != null && t.trim().isNotEmpty && context.mounted) {
                  await _send(context, a, 'texto', t.trim());
                }
              }),
          ]);
        },
      );
}
