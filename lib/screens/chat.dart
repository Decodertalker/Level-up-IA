import 'dart:convert';
import 'package:flutter/material.dart';
import '../ai.dart';
import '../state.dart';
import '../store.dart';
import '../theme.dart';

class Chat extends StatefulWidget {
  const Chat({super.key, required this.state});
  final AppState state;

  @override
  State<Chat> createState() => _ChatState();
}

class _ChatState extends State<Chat> {
  final field = TextEditingController();
  List<Map<String, String>> turns = [];
  bool busy = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final raw = await Store.text('ia_chat');
    var saved = <Map<String, String>>[];
    if (raw != null) {
      try {
        saved = [
          for (final t in jsonDecode(raw) as List)
            Map<String, String>.from(t as Map)
        ];
      } catch (_) {}
    }
    if (mounted) {
      setState(() {
        turns = saved;
        busy = false;
      });
    }
  }

  Future<void> _send() async {
    final text = field.text.trim();
    if (text.isEmpty || busy) return;
    final next = [
      ...turns,
      {'role': 'user', 'text': text}
    ];
    setState(() {
      turns = next;
      busy = true;
      error = null;
    });
    field.clear();
    try {
      final answer = await Ai.ask(widget.state.profile, next,
          extra: widget.state.summary());
      final all = [
        ...next,
        {'role': 'model', 'text': answer}
      ];
      // Se recuerdan los últimos 10 intercambios.
      final kept = all.length > 20 ? all.sublist(all.length - 20) : all;
      await Store.setText('ia_chat', jsonEncode(kept));
      if (mounted) setState(() => turns = kept);
    } catch (e) {
      if (mounted) {
        setState(() {
          turns = next.sublist(0, next.length - 1);
          error = '$e';
        });
        field.text = text;
      }
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => HoloBackground(
        child: Scaffold(
          appBar: AppBar(
              title: const Text('Coach'), backgroundColor: Colors.transparent),
          body: SafeArea(
            child: Column(children: [
              Expanded(
                child: ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(16),
                  itemCount: turns.length,
                  itemBuilder: (_, i) {
                    final t = turns[turns.length - 1 - i];
                    final mine = t['role'] == 'user';
                    return Align(
                      alignment:
                          mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: EdgeInsets.only(
                            bottom: 10, left: mine ? 40 : 0, right: mine ? 0 : 24),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: mine ? const Color(0xFF3B2A7A) : panel,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: mine ? violet : line),
                        ),
                        child: SelectableText(t['text'] ?? ''),
                      ),
                    );
                  },
                ),
              ),
              if (busy) const LinearProgressIndicator(),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(error!, style: const TextStyle(color: Colors.redAccent)),
                ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      controller: field,
                      minLines: 1,
                      maxLines: 4,
                      decoration: const InputDecoration(
                          hintText: 'Escribe a tu Coach',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.all(Radius.circular(28)))),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                      tooltip: 'Enviar',
                      onPressed: busy ? null : _send,
                      icon: const Icon(Icons.send)),
                ]),
              ),
            ]),
          ),
        ),
      );
}
