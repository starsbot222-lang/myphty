import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../editor/widgets/controls.dart';
import '../model/project.dart';
import '../scene/scene_view.dart';

/// Real-time preview with the published experience in a desktop browser
/// frame, a phone frame, or full screen. All visitor interactions are live.
class PreviewScreen extends StatefulWidget {
  const PreviewScreen({super.key, required this.project, this.device = 'desktop'});
  final Project project;
  final String device;

  @override
  State<PreviewScreen> createState() => _PreviewScreenState();
}

class _PreviewScreenState extends State<PreviewScreen> {
  late String device = widget.device;
  int _run = 0;

  @override
  Widget build(BuildContext context) {
    final viewer = GreetingViewer(key: ValueKey('run$_run$device'), project: widget.project);
    return Scaffold(
      backgroundColor: const Color(0xFF07070C),
      body: SafeArea(
        child: Column(children: [
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(children: [
                IconBtn(icon: Icons.close, tooltip: 'Back to editor', onTap: () => Navigator.pop(context)),
                const SizedBox(width: 8),
                const Text('Preview', style: TextStyle(fontWeight: FontWeight.w700)),
                const Spacer(),
                for (final d in const [('desktop', Icons.desktop_windows, 'Desktop'), ('mobile', Icons.smartphone, 'Mobile'), ('full', Icons.fullscreen, 'Full')])
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: IconBtn(icon: d.$2, tooltip: d.$3, active: device == d.$1, onTap: () => setState(() => device = d.$1)),
                  ),
                const SizedBox(width: 8),
                IconBtn(icon: Icons.replay, tooltip: 'Restart', onTap: () => setState(() => _run++)),
              ]),
            ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              switchInCurve: Curves.easeOutCubic,
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: ScaleTransition(scale: Tween(begin: 0.96, end: 1.0).animate(a), child: child),
              ),
              child: KeyedSubtree(
                key: ValueKey(device),
                child: switch (device) {
                  'mobile' => _PhoneFrame(child: viewer),
                  'full' => viewer,
                  _ => _BrowserFrame(child: viewer),
                },
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _BrowserFrame extends StatelessWidget {
  const _BrowserFrame({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final w = math.min(c.maxWidth - 32, 1280.0);
      final h = math.min(c.maxHeight - 32, w * 10 / 16 + 36);
      return Center(
        child: Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            color: const Color(0xFF1B1B26),
            borderRadius: BorderRadius.circular(12),
            boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 40)],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(children: [
                for (final col in const [Color(0xFFFF5F57), Color(0xFFFFBD2E), Color(0xFF28C840)])
                  Container(margin: const EdgeInsets.only(right: 6), width: 11, height: 11, decoration: BoxDecoration(color: col, shape: BoxShape.circle)),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(6)),
                    child: const Text('your-greeting.link', style: TextStyle(fontSize: 11, color: AppColors.muted)),
                  ),
                ),
                const SizedBox(width: 60),
              ]),
            ),
            Expanded(child: child),
          ]),
        ),
      );
    });
  }
}

class _PhoneFrame extends StatelessWidget {
  const _PhoneFrame({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      const pw = 390.0, ph = 844.0;
      final s = math.min(1.0, math.min((c.maxWidth - 24) / (pw + 24), (c.maxHeight - 24) / (ph + 24)));
      return Center(
        child: SizedBox(
          width: (pw + 24) * s,
          height: (ph + 24) * s,
          child: FittedBox(
            child: Container(
              width: pw + 24,
              height: ph + 24,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF15151C),
                borderRadius: BorderRadius.circular(56),
                border: Border.all(color: const Color(0xFF34343F), width: 2),
                boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 40)],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(44),
                child: Stack(children: [
                  Positioned.fill(child: MediaQuery(data: MediaQuery.of(context).copyWith(size: const Size(pw, ph)), child: child)),
                  Align(
                    alignment: Alignment.topCenter,
                    child: Container(
                      margin: const EdgeInsets.only(top: 10),
                      width: 120,
                      height: 32,
                      decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(20)),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
    });
  }
}
