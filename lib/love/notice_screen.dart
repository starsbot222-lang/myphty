import 'package:flutter/material.dart';

import 'greeting.dart';
import 'strings.dart';
import 'ui.dart';
import 'web_bridge.dart';
import 'word_field.dart';

/// Shown instead of the story when a link has expired or cannot be opened.
class NoticeScreen extends StatelessWidget {
  const NoticeScreen(this.title, this.text, {super.key, required this.s, required this.palette, this.onRetry});
  final String title, text;
  final S s;
  final LovePalette palette;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Scaffold(
      backgroundColor: p.dark,
      body: LoveBackground(
        palette: p,
        calm: true,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(28),
                child: Column(children: [
                  Icon(Icons.heart_broken_outlined, size: 64, color: p.pale),
                  const SizedBox(height: 20),
                  Text(title, textAlign: TextAlign.center, style: serifStyle(onRetry == null ? 38 : 28, weight: 600)),
                  const SizedBox(height: 10),
                  Text(text, textAlign: TextAlign.center, style: TextStyle(color: p.pale, fontSize: 16, height: 1.4)),
                  const SizedBox(height: 32),
                  if (onRetry != null) LoveButton(s.retry, palette: p, onTap: onRetry!) else LoveButton(s.own, palette: p, onTap: openBot),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
