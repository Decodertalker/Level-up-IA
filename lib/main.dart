import 'package:flutter/material.dart';
import 'screens/home.dart';
import 'screens/onboarding.dart';
import 'store.dart';
import 'theme.dart';

void main() => runApp(const LevelUpApp());

class LevelUpApp extends StatelessWidget {
  const LevelUpApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Level Up',
        debugShowCheckedModeBanner: false,
        theme: appTheme(),
        builder: (context, child) => HoloBackground(child: child!),
        home: const Root(),
      );
}

class Root extends StatefulWidget {
  const Root({super.key});
  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> {
  Map<String, dynamic>? profile;
  bool loading = true;
  bool editing = false;

  @override
  void initState() {
    super.initState();
    Store.load().then((p) => setState(() {
          profile = p;
          loading = false;
        }));
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (profile == null || editing) {
      return Onboarding(
        initial: profile ?? {},
        onCancel: editing ? () => setState(() => editing = false) : null,
        onDone: (data) async {
          await Store.save(data);
          setState(() {
            profile = data;
            editing = false;
          });
        },
      );
    }
    return Home(
      profile: profile!,
      onEdit: () => setState(() => editing = true),
      onDelete: () async {
        await Store.clear();
        setState(() => profile = null);
      },
    );
  }
}
