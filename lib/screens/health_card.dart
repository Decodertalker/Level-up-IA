import 'dart:async';
import 'package:flutter/material.dart';
import 'package:health/health.dart';
import '../ai.dart';
import '../native.dart';
import '../theme.dart';

/// Datos de Samsung Health leídos por medio de Health Connect.
class HealthCard extends StatefulWidget {
  const HealthCard(
      {super.key, this.onData, required this.gymTime, required this.trainingDay});
  final String gymTime;
  final bool trainingDay;

  /// Se llama cuando llegan datos nuevos.
  final VoidCallback? onData;

  @override
  State<HealthCard> createState() => _HealthCardState();
}

class _HealthCardState extends State<HealthCard> with WidgetsBindingObserver {
  static const types = [
    HealthDataType.STEPS,
    HealthDataType.SLEEP_SESSION,
    HealthDataType.HEART_RATE,
    HealthDataType.WEIGHT,
    HealthDataType.BODY_FAT_PERCENTAGE,
  ];

  final health = Health();
  final values = <HealthDataType, String>{};
  final numbers = <String, num>{};
  Timer? timer;
  bool connected = false;
  bool busy = false;
  String? message;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
    // Mientras la app está abierta revisa cada 5 minutos.
    timer = Timer.periodic(const Duration(minutes: 5), (_) => _refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    super.dispose();
  }

  // Se actualiza solo cada vez que vuelves a la app.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _connect() async {
    try {
      await health.configure();
      final ok = await health.requestAuthorization(types,
          permissions: [for (final _ in types) HealthDataAccess.READ]);
      if (!ok) {
        if (mounted) {
          setState(() => message =
              'No se dieron permisos. Revisa Health Connect > Level Up.');
        }
        return;
      }
      await _refresh();
    } catch (e) {
      if (mounted) setState(() => message = 'No se pudo conectar: $e');
    }
  }

  Future<void> _refresh() async {
    if (busy) return;
    busy = true;
    final found = <HealthDataType, String>{};
    numbers.clear();
    var granted = false;
    String? problem;
    try {
      await health.configure();
      final now = DateTime.now();
      for (final type in types) {
        try {
          final has = await health.hasPermissions([type],
              permissions: [HealthDataAccess.READ]);
          if (has != true) continue;
          granted = true;
          final text = await _read(type, now);
          if (text != null) found[type] = text;
        } catch (e) {
          problem = 'Algún dato no se pudo leer: $e';
        }
      }
    } catch (e) {
      problem = 'Health Connect no respondió: $e';
    }
    busy = false;
    const names = {
      HealthDataType.STEPS: 'Pasos de hoy',
      HealthDataType.SLEEP_SESSION: 'Último sueño',
      HealthDataType.HEART_RATE: 'Último pulso',
      HealthDataType.WEIGHT: 'Peso',
      HealthDataType.BODY_FAT_PERCENTAGE: 'Grasa corporal',
    };
    HealthSnapshot.update(
        {for (final e in found.entries) names[e.key]!: e.value},
        Map.of(numbers));
    if (!mounted) return;
    setState(() {
      connected = granted;
      message = problem;
      values
        ..clear()
        ..addAll(found);
    });
    widget.onData?.call();
  }

  Future<String?> _read(HealthDataType type, DateTime now) async {
    final today = DateTime(now.year, now.month, now.day);
    if (type == HealthDataType.STEPS) {
      final int? steps = await health.getTotalStepsInInterval(today, now);
      if (steps == null) return null;
      numbers['pasos'] = steps;
      return '$steps';
    }
    final start = switch (type) {
      // Desde las 6 p. m. de ayer.
      HealthDataType.SLEEP_SESSION => today.subtract(const Duration(hours: 6)),
      HealthDataType.HEART_RATE => now.subtract(const Duration(hours: 24)),
      _ => now.subtract(const Duration(days: 29)),
    };
    final points = await health.getHealthDataFromTypes(
        types: [type], startTime: start, endTime: now);
    if (points.isEmpty) return null;

    if (type == HealthDataType.SLEEP_SESSION) {
      // La sesión más larga, para no sumar registros repetidos.
      final longest = points
          .map((p) => p.dateTo.difference(p.dateFrom))
          .reduce((a, b) => a > b ? a : b);
      numbers['sueno'] = longest.inMinutes;
      return '${longest.inHours} h ${longest.inMinutes % 60} min';
    }

    final latest =
        points.reduce((a, b) => a.dateTo.isAfter(b.dateTo) ? a : b);
    final value = latest.value;
    if (value is! NumericHealthValue) return null;
    final n = value.numericValue;
    return switch (type) {
      HealthDataType.HEART_RATE => '${n.round()} lpm',
      HealthDataType.WEIGHT => '${n.toStringAsFixed(1)} kg',
      _ => '${n.toStringAsFixed(1)} %',
    };
  }

  Widget _tile({required Widget child, VoidCallback? onTap, double height = 118}) =>
      Material(
        color: const Color(0x08FFFFFF),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0x22FFFFFF))),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: height,
            padding: const EdgeInsets.all(8),
            child: child,
          ),
        ),
      );

  static const _orange = red;
  static const _green = Color(0xFFEFE6D4);

  Widget _value(String label, String value,
          {String? foot, double size = 36, bool pill = false}) =>
      Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(label,
            style: const TextStyle(
                color: _orange, fontSize: 10, letterSpacing: 2)),
        Expanded(
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value,
                  style: TextStyle(
                      fontSize: size,
                      fontWeight: FontWeight.w700,
                      color: Colors.white)),
            ),
          ),
        ),
        if (foot != null)
          Container(
            padding: EdgeInsets.symmetric(horizontal: pill ? 10 : 0, vertical: 2),
            decoration: pill
                ? BoxDecoration(
                    color: _green.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(99))
                : null,
            child: Text(foot,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: pill ? _green : muted, fontSize: 11)),
          ),
      ]);

  String get _gymLeft {
    if (!widget.trainingDay) return 'Descanso';
    final p = widget.gymTime.split(':');
    final now = DateTime.now();
    final diff = int.parse(p[0]) * 60 +
        int.parse(p[1]) -
        (now.hour * 60 + now.minute);
    if (diff <= 0) return diff > -90 ? '¡Ahora!' : 'Pasó';
    return diff >= 60 ? '${diff ~/ 60} h ${diff % 60} m' : '$diff min';
  }

  Widget _media(IconData icon, String action, String tip, {double size = 28}) =>
      IconButton(
        tooltip: tip,
        iconSize: size,
        color: red,
        onPressed: () => Native.music(action),
        icon: Icon(icon),
      );

  @override
  Widget build(BuildContext context) {
    final steps = numbers['pasos'];
    Widget pair(Widget a, Widget b) => Row(children: [
          Expanded(child: a),
          const SizedBox(width: 8),
          Expanded(child: b),
        ]);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.all(0),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                pair(
                  _tile(child: const Clock()),
                  _tile(
                      onTap: _refresh,
                      child: _value('PASOS', values[HealthDataType.STEPS] ?? '—',
                          foot: steps == null
                              ? 'Toca para actualizar'
                              : '${(steps / 70).round()}% de 7000')),
                ),
                const SizedBox(height: 8),
                pair(
                  _tile(
                      child: _value(
                          'SUEÑO', values[HealthDataType.SLEEP_SESSION] ?? '—',
                          size: 30, foot: 'Última sesión')),
                  _tile(
                      child: _value('PULSO', values[HealthDataType.HEART_RATE] ?? '—',
                          size: 30, foot: 'Último registro')),
                ),
                const SizedBox(height: 8),
                pair(
                  _tile(
                      child: _value('PESO', values[HealthDataType.WEIGHT] ?? '—',
                          size: 28,
                          foot:
                              'Grasa ${values[HealthDataType.BODY_FAT_PERCENTAGE] ?? '—'}')),
                  _tile(
                      child: _value('GYM', _gymLeft,
                          size: 30,
                          pill: true,
                          foot: widget.trainingDay
                              ? 'Hora: ${widget.gymTime}'
                              : 'Recupera')),
                ),
                const SizedBox(height: 8),
                _tile(
                  height: 100,
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Text('MÚSICA',
                        style: TextStyle(color: _orange, fontSize: 10, letterSpacing: 2)),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                      _media(Icons.skip_previous, 'anterior', 'Anterior'),
                      _media(Icons.play_circle_outline, 'pausa', 'Reproducir o pausar',
                          size: 40),
                      _media(Icons.skip_next, 'siguiente', 'Siguiente'),
                    ]),
                  ]),
                ),
              ]),
        ),
        if (!connected)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: FilledButton(
                onPressed: _connect,
                child: const Text('Conectar Samsung Health')),
          ),
        if (message != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(message!, style: const TextStyle(color: muted)),
          ),
      ]),
    );
  }
}

/// Reloj del tablero.
class Clock extends StatefulWidget {
  const Clock({super.key});
  @override
  State<Clock> createState() => _ClockState();
}

class _ClockState extends State<Clock> {
  late final Timer timer =
      Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    timer;
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    const days = ['LUN', 'MAR', 'MIÉ', 'JUE', 'VIE', 'SÁB', 'DOM'];
    final hour = n.hour % 12 == 0 ? 12 : n.hour % 12;
    return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Expanded(
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${two(hour)}:${two(n.minute)}',
                  style: const TextStyle(
                      fontSize: 46, fontWeight: FontWeight.w800)),
              const SizedBox(width: 4),
              Column(children: [
                Text(two(n.second), style: const TextStyle(fontSize: 18)),
                Text(n.hour < 12 ? 'AM' : 'PM',
                    style: const TextStyle(color: muted, fontSize: 13)),
              ]),
            ]),
          ),
        ),
      ),
      Text('${days[n.weekday - 1]} ${n.day}/${n.month}',
          style: const TextStyle(color: muted, fontSize: 11)),
    ]);
  }
}
