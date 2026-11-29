import 'dart:async';
import 'package:flutter/material.dart';
import 'package:health/health.dart';
import '../ai.dart';
import '../theme.dart';

/// Datos de Samsung Health leídos por medio de Health Connect.
class HealthCard extends StatefulWidget {
  const HealthCard({super.key, this.onData});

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

  Widget _tile(String name, HealthDataType type) => Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        decoration: BoxDecoration(
          border: Border.all(color: line),
          gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [blue.withValues(alpha: 0.14), Colors.transparent]),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(name,
              textAlign: TextAlign.center,
              style: const TextStyle(color: muted, fontSize: 11)),
          const SizedBox(height: 4),
          FittedBox(
            child: Text(values[type] ?? '—',
                style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    shadows: [Shadow(color: blue, blurRadius: 10)])),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) => NeonPanel(
        title: 'ESTADO',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (connected)
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.25,
              children: [
                _tile('Pasos', HealthDataType.STEPS),
                _tile('Sueño', HealthDataType.SLEEP_SESSION),
                _tile('Pulso', HealthDataType.HEART_RATE),
                _tile('Peso', HealthDataType.WEIGHT),
                _tile('Grasa', HealthDataType.BODY_FAT_PERCENTAGE),
                InkWell(
                  onTap: _refresh,
                  child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.sync, color: blue),
                        Text('Actualizar', style: TextStyle(fontSize: 11)),
                      ]),
                ),
              ],
            )
          else
            FilledButton(
                onPressed: _connect,
                child: const Text('Conectar Samsung Health')),
          if (message != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(message!, style: const TextStyle(color: muted)),
            ),
        ]),
      );
}
