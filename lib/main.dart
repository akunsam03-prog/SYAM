import 'package:flutter/material.dart';
import 'engine/master_store.dart';
import 'engine/brand_store.dart';
import 'engine/session_store.dart';
import 'screens/home_shell.dart';
import 'theme/mmi_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await MasterStore.instance.init();
  await BrandStore.instance.init();
  await SessionStore.instance.init();
  runApp(const MmiSupportApp());
}

class MmiSupportApp extends StatelessWidget {
  const MmiSupportApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Support by Syam',
      debugShowCheckedModeBanner: false,
      theme: MmiTheme.build(),
      home: const HomeShell(),
    );
  }
}