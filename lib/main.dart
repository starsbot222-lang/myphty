import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'love/greeting.dart';
import 'love/link_screen.dart';
import 'love/start_screen.dart';

void main() => runApp(const LoveApp());

class LoveApp extends StatelessWidget {
  const LoveApp({super.key});

  @override
  Widget build(BuildContext context) {
    final token = Uri.base.queryParameters['g']; // in a shared link
    return MaterialApp(
      title: 'Myphty',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('uz'), Locale('ru')],
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: palettes.first.accent, brightness: Brightness.dark),
        scaffoldBackgroundColor: palettes.first.dark,
      ),
      home: token == null ? const StartScreen() : LinkScreen(token: token),
    );
  }
}
