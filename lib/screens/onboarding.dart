import 'package:flutter/material.dart';
import '../questions.dart';
import '../theme.dart';

class Onboarding extends StatefulWidget {
  const Onboarding(
      {super.key, required this.initial, required this.onDone, this.onCancel});
  final Map<String, dynamic> initial;
  final ValueChanged<Map<String, dynamic>> onDone;
  final VoidCallback? onCancel;

  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  late final Map<String, dynamic> data = Map.of(widget.initial);
  final field = TextEditingController();
  int index = 0;
  String? error;

  Question get q => questions[index];

  @override
  void initState() {
    super.initState();
    _fill();
  }

  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  void _fill() {
    if (q.kind == Kind.text || q.kind == Kind.number) {
      field.text = '${data[q.id] ?? ''}';
    }
  }

  bool _validate() {
    if (q.kind == Kind.text || q.kind == Kind.number) {
      final v = field.text.trim();
      if (v.isEmpty) {
        data.remove(q.id);
        if (q.optional) return true;
        error = 'Responde para continuar';
        return false;
      }
      if (q.kind == Kind.number) {
        final n = double.tryParse(v.replaceAll(',', '.'));
        if (n == null || n < q.min || n > q.max) {
          error = 'Escribe un número entre ${q.min.toInt()} y ${q.max.toInt()}';
          return false;
        }
        data[q.id] = n == n.roundToDouble() ? n.toInt() : n;
      } else {
        data[q.id] = v;
      }
      return true;
    }
    final v = data[q.id];
    if (v == null || (v is List && v.isEmpty)) {
      error = 'Elige una opción';
      return false;
    }
    return true;
  }

  void _next() {
    setState(() {
      error = null;
      if (!_validate()) return;
      if (index == questions.length - 1) {
        widget.onDone(data);
        return;
      }
      index++;
      _fill();
    });
  }

  void _back() {
    setState(() {
      error = null;
      index--;
      _fill();
    });
  }

  Widget _input() {
    if (q.kind == Kind.text || q.kind == Kind.number) {
      return TextField(
        key: ValueKey(q.id),
        controller: field,
        keyboardType: q.kind == Kind.number
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        onSubmitted: (_) => _next(),
        decoration: const InputDecoration(
            border: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(99))),
            hintText: 'Tu respuesta'),
      );
    }
    final multi = q.kind == Kind.multi;
    final selected = multi
        ? List<String>.from(data[q.id] as List? ?? const [])
        : <String>[if (data[q.id] != null) data[q.id] as String];
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final o in q.options)
        FilterChip(
          label: Text(o),
          shape: const StadiumBorder(),
          selected: selected.contains(o),
          selectedColor: violet.withValues(alpha: 0.55),
          onSelected: (on) => setState(() {
            error = null;
            if (!multi) {
              data[q.id] = o;
              return;
            }
            on ? selected.add(o) : selected.remove(o);
            if (on && o == 'Ninguno') selected.removeWhere((x) => x != o);
            if (on && o != 'Ninguno') selected.remove('Ninguno');
            data[q.id] = selected;
          }),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: index == 0 && widget.onCancel == null,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          index > 0 ? _back() : widget.onCancel?.call();
        },
        child: Scaffold(
          body: SafeArea(
            child: ListView(padding: const EdgeInsets.all(20), children: [
              const Text('LEVEL UP', style: titleStyle),
              const SizedBox(height: 6),
              Text('Registro ${index + 1} de ${questions.length}',
                  style: const TextStyle(color: muted)),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                  value: (index + 1) / questions.length,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(99)),
              const SizedBox(height: 24),
              NeonPanel(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(q.label,
                          style: const TextStyle(
                              fontSize: 19, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 18),
                      _input(),
                      if (error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(error!,
                              style: const TextStyle(color: Colors.redAccent)),
                        ),
                    ]),
              ),
              FilledButton(
                onPressed: _next,
                child: Text(
                    index == questions.length - 1 ? 'Finalizar' : 'Siguiente'),
              ),
              if (index > 0)
                TextButton(onPressed: _back, child: const Text('Atrás'))
              else if (widget.onCancel != null)
                TextButton(
                    onPressed: widget.onCancel, child: const Text('Cancelar')),
            ]),
          ),
        ),
      );
}
