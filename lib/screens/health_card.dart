import 'package:flutter/material.dart';
import 'package:health/health.dart';
import '../ai.dart';
import '../theme.dart';

/// Datos de Samsung Health leídos por medio de Health Connect.
class HealthCard extends StatefulWidget {
  const HealthCard({super.key});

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
  bool connected = false;
  bool busy = false;
  String? message;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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
        {for (final e in found.entries) names[e.key]!: e.value});
    if (!mounted) return;
    setState(() {
      connected = granted;
      message = problem;
      values
        ..clear()
        ..addAll(found);
    });
  }

  Future<String?> _read(HealthDataType type, DateTime now) async {
    final today = DateTime(now.year, now.month, now.day);
    if (type == HealthDataType.STEPS) {
      final int? steps = await health.getTotalStepsInInterval(today, now);
      return steps == null ? null : '$steps';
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

  Widget _row(String name, HealthDataType type) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(children: [
          Expanded(child: Text(name, style: const TextStyle(color: muted))),
          Text(values[type] ?? 'Sin datos',
              style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
      );

  @override
  Widget build(BuildContext context) => NeonPanel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('SAMSUNG HEALTH',
              style: TextStyle(color: blue, letterSpacing: 2)),
          if (connected) ...[
            _row('Pasos de hoy', HealthDataType.STEPS),
            _row('Último sueño', HealthDataType.SLEEP_SESSION),
            _row('Último pulso', HealthDataType.HEART_RATE),
            _row('Peso', HealthDataType.WEIGHT),
            _row('Grasa corporal', HealthDataType.BODY_FAT_PERCENTAGE),
          ],
          if (message != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(message!, style: const TextStyle(color: muted)),
            ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: connected ? _refresh : _connect,
            child: Text(connected ? 'Actualizar' : 'Conectar Samsung Health'),
          ),
        ]),
      );
}
