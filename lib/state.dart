import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'ai.dart';
import 'native.dart';
import 'reminders.dart';
import 'store.dart';

const moods = [
  'Bien', 'Con energía', 'Cansado', 'Estrés o ánimo bajo',
  'Dolor o golpe', 'Enfermo'
];
const meals = ['Desayuno', 'Almuerzo', 'Cena'];
const mealHours = {'Desayuno': 7, 'Almuerzo': 12, 'Cena': 19};
const weekdays = [
  'lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'
];

/// Pregunta pendiente del Coach según la hora.
enum Ask { schedule, mood, meal, gym, result }

class Pending {
  const Pending(this.ask, [this.meal]);
  final Ask ask;
  final String? meal;
}

String dayKey(DateTime d) => d.toIso8601String().substring(0, 10);

/// Estado de la app: horario, registro del día, historial y experiencia.
class AppState extends ChangeNotifier {
  AppState(this.profile);
  final Map<String, dynamic> profile;

  Map<String, dynamic>? settings;
  Map<String, dynamic> day = {};
  List<dynamic> history = [];
  int xp = 0;
  String notes = '';
  String musicSummary = '';
  bool aiActive = false;
  bool ready = false;
  bool busy = false;
  String? error;

  int get level => 1 + xp ~/ 100;
  String get rank => level >= 50
      ? 'S'
      : level >= 35
          ? 'A'
          : level >= 22
              ? 'B'
              : level >= 12
                  ? 'C'
                  : level >= 5
                      ? 'D'
                      : 'E';

  List<int> get trainDays => List<int>.from(
      settings?['days'] as List? ?? const [1, 2, 3, 4, 5]);
  String get gymTime =>
      (day['gymTime'] ?? settings?['gym'] ?? '18:00') as String;
  bool get isTrainingDay => trainDays.contains(DateTime.now().weekday);

  Map<String, dynamic>? get plan => day['plan'] as Map<String, dynamic>?;
  List<Map<String, dynamic>> get exercises => [
        for (final e in (plan?['ejercicios'] as List? ?? const []))
          Map<String, dynamic>.from(e as Map)
      ];
  Map<String, dynamic> get eaten =>
      Map<String, dynamic>.from(day['meals'] as Map? ?? const {});

  int setsOf(Map<String, dynamic> e) =>
      (int.tryParse('${e['series']}') ?? 3).clamp(1, 10);
  int doneSets(int i) =>
      ((day['done'] as Map?)?['$i'] as int?) ?? 0;
  int get totalSets => exercises.fold(0, (a, e) => a + setsOf(e));
  int get completedSets {
    var n = 0;
    for (var i = 0; i < exercises.length; i++) {
      n += doneSets(i);
    }
    return n;
  }

  String? mealSuggestion(String meal) {
    for (final m in (plan?['comidas'] as List? ?? const [])) {
      if (m is Map && '${m['momento']}'.toLowerCase() == meal.toLowerCase()) {
        return '${m['detalle']}';
      }
    }
    return null;
  }

  static dynamic _decode(String? raw) {
    if (raw == null) return null;
    try {
      return jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }

  Future<void> load() async {
    final s = _decode(await Store.text('ajustes'));
    settings = s is Map<String, dynamic> ? s : null;
    final d = _decode(await Store.text('dia'));
    day = d is Map<String, dynamic> ? d : {};
    final h = _decode(await Store.text('historial'));
    history = h is List ? h : [];
    xp = int.tryParse(await Store.text('xp') ?? '') ?? 0;
    notes = await Store.text('notas') ?? '';
    musicSummary = await Native.musicSummary();
    aiActive = await Store.text('ia_clave') != null;
    await newDayIfNeeded();
    ready = true;
    notifyListeners();
    if (settings != null) await Reminders.schedule(trainDays, '${settings!['gym']}');
    await _markAnswered();
    await applyAnswers();
  }

  /// Avisa a Android qué preguntas ya no hace falta enviar hoy.
  Future<void> _markAnswered() => Native.answered('${day['date']}', [
        if (day['mood'] != null) 1,
        if (eaten['Desayuno'] != null) 2,
        if (eaten['Almuerzo'] != null) 3,
        if (eaten['Cena'] != null) 4,
        if (day['gym'] != null) 5,
        if (day['result'] != null || day['gym'] == 'No puedo') 6,
      ]);

  /// Guarda lo que respondiste desde las notificaciones.
  Future<void> applyAnswers() async {
    musicSummary = await Native.musicSummary();
    await applyWatch();
    final list = await Native.takeAnswers();
    var newMood = false;
    for (final a in list) {
      final id = a['id'];
      final action = '${a['accion']}';
      final text = '${a['texto'] ?? ''}'.trim();
      Map<String, dynamic>? target;
      if (a['fecha'] == day['date']) {
        target = day;
      } else {
        for (final h in history) {
          if (h is Map<String, dynamic> && h['date'] == a['fecha']) target = h;
        }
      }
      if (target == null) continue;
      final today = identical(target, day);
      if (id == 1) {
        // Si escribiste en vez de elegir, la IA decide según tu texto.
        target['mood'] = moods.contains(action)
            ? action
            : (text.isEmpty ? 'Bien' : 'Ver detalle');
        if (text.isNotEmpty) target['detail'] = text;
        if (today) newMood = true;
      } else if (id == 2 || id == 3 || id == 4) {
        final map = Map<String, dynamic>.from(target['meals'] as Map? ?? {});
        final meal = meals[(id as int) - 2];
        final value = text.isNotEmpty ? text : 'Omitida';
        if (map[meal] == null && value != 'Omitida') xp += 10;
        map[meal] = value;
        target['meals'] = map;
      } else if (id == 5) {
        target['gym'] = action;
      } else if (id == 6) {
        target['result'] = text.isEmpty ? action : text;
      }
    }
    if (list.isNotEmpty) {
      await Store.setText('historial', jsonEncode(history));
      await _save();
    }
    if (newMood || (day['mood'] != null && plan == null && error == null)) {
      await generatePlan();
    }
    await syncWatch();
  }

  /// Archiva el día anterior y empieza uno nuevo.
  Future<void> newDayIfNeeded() async {
    final today = dayKey(DateTime.now());
    if (day['date'] == today) return;
    if (day['date'] != null) {
      final old = Map<String, dynamic>.from(day);
      final p = old.remove('plan');
      if (p is Map) old['rutina'] = p['titulo'];
      history = [...history, old];
      if (history.length > 14) history = history.sublist(history.length - 14);
      await Store.setText('historial', jsonEncode(history));
    }
    day = {'date': today};
    error = null;
    await _save();
  }

  Future<void> _save() async {
    await Store.setText('dia', jsonEncode(day));
    await Store.setText('xp', '$xp');
    notifyListeners();
    await _markAnswered();
    await syncWatch();
  }

  Future<void> refreshMusic() async => musicSummary = await Native.musicSummary();

  /// Lo que pregunta el Coach, en forma sencilla para el reloj.
  Map<String, dynamic>? _watchAsk() {
    final p = pending;
    if (p == null) return null;
    switch (p.ask) {
      case Ask.mood:
        return {'id': 1, 'q': '¿Cómo te sientes hoy?', 'op': moods};
      case Ask.meal:
        final m = p.meal!;
        return {
          'id': 2 + meals.indexOf(m),
          'q': '¿Qué comiste en el ${m.toLowerCase()}?',
          'op': ['Omitida'],
          'voz': true
        };
      case Ask.gym:
        return {'id': 5, 'q': '¿Vas al gym hoy?', 'op': ['Voy', 'No puedo']};
      case Ask.result:
        return {
          'id': 6,
          'q': '¿Cómo te fue en el gym?',
          'op': ['Completé todo', 'Hice una parte', 'No pude'],
          'voz': true
        };
      case Ask.schedule:
        return null;
    }
  }

  /// Manda el estado del día al reloj.
  bool _syncing = false;

  Future<void> syncWatch() async {
    if (settings == null || _syncing) return;
    _syncing = true;
    try {
      await applyWatch();
      await Native.wear(jsonEncode({
        'fecha': day['date'],
        'titulo': plan?['titulo'],
        'descanso': plan?['descanso'] == true || !isTrainingDay,
        'ej': [
          for (var i = 0; i < exercises.length; i++)
            {
              'n': '${exercises[i]['nombre']}',
              's': setsOf(exercises[i]),
              'r': '${exercises[i]['reps']}',
              'd': int.tryParse('${exercises[i]['descanso']}') ?? 60,
              'h': doneSets(i),
            }
        ],
        'ask': _watchAsk(),
        'ctx': summary(),
      }));
    } catch (_) {}
    _syncing = false;
  }

  /// Aplica las series que marcaste desde el reloj.
  Future<void> applyWatch() async {
    final events = await Native.takeWatchEvents();
    for (final e in events) {
      if (e['fecha'] != day['date']) continue;
      final i = e['ej'] as int;
      if (i < 0 || i >= exercises.length) continue;
      for (var k = 0; k < ((e['n'] as int?) ?? 1); k++) {
        await completeSet(i);
      }
    }
  }

  Future<void> saveSchedule(List<int> days, String gym) async {
    settings = {'days': days..sort(), 'gym': gym};
    day.remove('gymTime');
    await Store.setText('ajustes', jsonEncode(settings));
    await _save();
    await Reminders.schedule(trainDays, gym);
  }

  Future<void> saveNotes(String text) async {
    notes = text.trim();
    await Store.setText('notas', notes);
    notifyListeners();
  }

  /// Vuelve a preguntar el estado.
  Future<void> askMoodAgain() async {
    day.remove('mood');
    await _save();
  }

  Pending? get pending {
    if (settings == null) return const Pending(Ask.schedule);
    final now = DateTime.now();
    final minutes = now.hour * 60 + now.minute;
    if (day['mood'] == null && now.hour >= 4) return const Pending(Ask.mood);
    final parts = gymTime.split(':');
    final gym = int.parse(parts[0]) * 60 + int.parse(parts[1]);
    if (isTrainingDay && day['mood'] != 'Enfermo') {
      if (day['gym'] == null && minutes >= gym - 45) {
        return const Pending(Ask.gym);
      }
      if (day['gym'] == 'Voy' && day['result'] == null && minutes >= gym + 75) {
        return const Pending(Ask.result);
      }
    }
    // Solo la comida más reciente que ya toca, para no acumular preguntas.
    for (final m in meals.reversed) {
      if (now.hour >= mealHours[m]!) {
        return eaten[m] == null ? Pending(Ask.meal, m) : null;
      }
    }
    return null;
  }

  Future<void> setMood(String mood, String detail) async {
    day['mood'] = mood;
    day['detail'] = detail.trim();
    await _save();
    await generatePlan();
  }

  Future<void> logMeal(String meal, String text) async {
    final map = eaten;
    final first = map[meal] == null;
    map[meal] = text;
    day['meals'] = map;
    if (first && text != 'Omitida') xp += 10;
    await _save();
  }

  Future<void> answerGym(String answer, {String? time}) async {
    if (time != null) {
      day['gymTime'] = time;
    } else {
      day['gym'] = answer;
    }
    await _save();
  }

  Future<void> setResult(String text) async {
    day['result'] = text;
    await _save();
  }

  Future<void> completeSet(int i) async {
    final done = Map<String, dynamic>.from(day['done'] as Map? ?? const {});
    final n = doneSets(i);
    if (n >= setsOf(exercises[i])) return;
    done['$i'] = n + 1;
    day['done'] = done;
    // La experiencia solo sube con series que no se habían contado hoy.
    final counted = (day['counted'] as int?) ?? 0;
    if (completedSets > counted) {
      day['counted'] = completedSets;
      xp += 5;
    }
    await _save();
  }

  Future<void> completeHabit() async {
    if (day['habit'] == true) return;
    day['habit'] = true;
    xp += 10;
    await _save();
  }

  Future<void> generatePlan() async {
    if (!aiActive || busy) return;
    busy = true;
    error = null;
    notifyListeners();
    final date = day['date'];
    final rest = !isTrainingDay || day['mood'] == 'Enfermo';
    try {
      final talk = await recentTalk();
      final raw = await Ai.ask(
        profile,
        [
          {
            'role': 'user',
            'text': 'Crea mi plan de hoy. '
                '${rest ? 'HOY ES DESCANSO: "descanso" debe ser true y "ejercicios" una lista vacía.' : 'Hoy es día de entrenamiento.'} '
                'Ten en cuenta mi registro y lo que te he contado. '
                'Responde solo con un JSON con esta forma: '
                '{"mensaje":"frase corta","descanso":false,"titulo":"nombre corto",'
                '"ejercicios":[{"nombre":"","series":3,"reps":"10-12","descanso":60}],'
                '"comidas":[{"momento":"Desayuno","detalle":""},{"momento":"Almuerzo","detalle":""},{"momento":"Cena","detalle":""}],'
                '"habito":"un hábito corto"}'
          }
        ],
        extra: talk.isEmpty ? summary() : '${summary()}\nLo que te he dicho en el chat:\n$talk',
        json: true,
      );
      final start = raw.indexOf('{');
      final end = raw.lastIndexOf('}');
      final parsed = jsonDecode(raw.substring(start, end + 1));
      if (parsed is! Map<String, dynamic> || parsed['ejercicios'] is! List) {
        throw AiError('El plan llegó incompleto. Intenta otra vez.');
      }
      if (rest) {
        parsed['descanso'] = true;
        parsed['ejercicios'] = <dynamic>[];
      }
      (parsed['ejercicios'] as List).removeWhere((e) => e is! Map);
      if (day['date'] == date) {
        day['plan'] = parsed;
        day.remove('done');
      }
    } on AiError catch (e) {
      error = e.message;
    } catch (_) {
      error = 'No pude leer el plan. Intenta otra vez.';
    }
    busy = false;
    await _save();
  }

  /// Contexto que la IA usa para "aprender" de ti.
  String summary() {
    final now = DateTime.now();
    final b = StringBuffer()
      ..writeln('Hoy es ${weekdays[now.weekday - 1]} ${dayKey(now)}.')
      ..writeln('Días de entrenamiento: ${trainDays.map((d) => weekdays[d - 1]).join(', ')}. Hora de gym: $gymTime.')
      ..writeln(isTrainingDay ? 'Hoy toca entrenar.' : 'Hoy es día de descanso: no propongas rutina de gym salvo que lo pida.');
    if (notes.isNotEmpty) b.writeln('Notas del usuario para recordar: $notes');
    final today = Map<String, dynamic>.from(day)..remove('plan');
    b.writeln('Registro de hoy: ${jsonEncode(today)}');
    if (plan != null) b.writeln('Plan de hoy: ${jsonEncode(plan)}');
    if (musicSummary.isNotEmpty) b.writeln(musicSummary);
    if (history.isNotEmpty) {
      final last = history.length > 7 ? history.sublist(history.length - 7) : history;
      b.writeln('Días anteriores: ${jsonEncode(last)}');
    }
    return b.toString();
  }

  /// Contexto del chat, incluido lo último que dijiste.
  Future<String> recentTalk() async {
    final list = _decode(await Store.text('ia_chat'));
    if (list is! List) return '';
    final said = [
      for (final t in list)
        if (t is Map && t['role'] == 'user') '- ${t['text']}'
    ];
    return said.join('\n');
  }
}
