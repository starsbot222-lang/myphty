import 'package:flutter/material.dart';

import 'editor/editor_screen.dart';
import 'editor/widgets/controls.dart';
import 'model/project.dart';
import 'model/templates.dart';
import 'scene/scene_view.dart';
import 'screens/home_screen.dart';

void main() {
  runApp(const GreetingStudioApp());
}

class GreetingStudioApp extends StatelessWidget {
  const GreetingStudioApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.accent,
      brightness: Brightness.dark,
      primary: AppColors.accent,
      secondary: AppColors.accent2,
      surface: AppColors.panel,
    );
    return MaterialApp(
      title: 'Morphy',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.bg,
        dialogTheme: const DialogThemeData(backgroundColor: AppColors.panel),
        tooltipTheme: const TooltipThemeData(waitDuration: Duration(milliseconds: 500)),
        sliderTheme: const SliderThemeData(activeTrackColor: AppColors.accent, thumbColor: Colors.white, inactiveTrackColor: AppColors.border),
        snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      ),
      home: _initialScreen(),
    );
  }
}

/// Deep links: `?template=rose&mode=advanced` opens the editor,
/// `?view=galaxy` plays a template full screen like a published greeting.
Widget _initialScreen() {
  final q = Uri.base.queryParameters;
  GreetingTemplate? find(String? id) => templates.where((t) => t.id == id).firstOrNull;
  final view = find(q['view']);
  final at = double.tryParse(q['t'] ?? '') ?? 0;
  if (view != null) return Scaffold(body: GreetingViewer(project: view.build(), startAt: at));
  final t = find(q['template']);
  if (t != null) return EditorScreen(project: t.build(), advanced: q['mode'] != 'easy', startAt: at);
  if (q['mode'] == 'blank') return EditorScreen(project: Project(background: BackgroundConfig(effects: [])));
  return const HomeScreen();
}
