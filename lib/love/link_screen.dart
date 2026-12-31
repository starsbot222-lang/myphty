import 'package:flutter/material.dart';

import 'birthday_screen.dart';
import 'greeting.dart';
import 'notice_screen.dart';
import 'server.dart';
import 'story_screen.dart';
import 'strings.dart';

/// Where a shared link leads: fetches the greeting, then plays it.
class LinkScreen extends StatefulWidget {
  const LinkScreen({super.key, required this.token});
  final String token;
  @override
  State<LinkScreen> createState() => _LinkScreenState();
}

class _LinkScreenState extends State<LinkScreen> {
  late var _greeting = Server.open(widget.token);
  var _answered = false;

  /// Lets the sender know, once, however often the greeting is watched again.
  void _answer(Future<void> Function() send) {
    if (_answered) return;
    _answered = true;
    send();
  }

  void _retry() => setState(() {
        _greeting = Server.open(widget.token);
      });

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _greeting,
        builder: (context, now) {
          if (now.connectionState != ConnectionState.done) {
            return Scaffold(body: Center(child: CircularProgressIndicator(color: palettes.first.pale)));
          }
          if (now.data case final g?) {
            return g.birthday
                ? BirthdayScreen(greeting: g, onWish: (wish) => _answer(() => Server.sendWish(widget.token, wish)))
                : StoryScreen(greeting: g, onYes: () => _answer(() => Server.sayYes(widget.token)));
          }
          final e = now.error is ServerError ? now.error! as ServerError : const ServerError('offline');
          final s = S(e.details['lang'] == 'ru');
          final palette = paletteOf(e.details['theme']);
          return switch (e.code) {
            'expired' => NoticeScreen(s.expired, s.expiredSub, s: s, palette: palette),
            'no_link' => NoticeScreen(s.noLink, s.noLinkSub, s: s, palette: palette),
            _ => NoticeScreen(s.problem(e.code), '', s: s, palette: palette, onRetry: _retry),
          };
        },
      );
}
