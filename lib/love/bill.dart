import 'package:flutter/material.dart';

import 'greeting.dart';
import 'server.dart';
import 'strings.dart';

/// What may be added to a greeting, one under another in one frame.
class GiftBox extends StatelessWidget {
  const GiftBox({super.key, required this.palette, required this.children});
  final LovePalette palette;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: palette.dark.withValues(alpha: .72),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: palette.pale.withValues(alpha: .35), width: 1.4),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, child) in children.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, indent: 58, color: palette.pale.withValues(alpha: .18)),
            child,
          ],
        ]),
      );
}

/// One of them. [made] says what has been chosen, if anything has.
class GiftTile extends StatelessWidget {
  const GiftTile(this.label, {super.key, required this.hint, required this.icon, this.made, required this.s, required this.palette, required this.onTap, required this.onClear});
  final String label, hint;
  final IconData icon;
  final String? made;
  final S s;
  final LovePalette palette;
  final VoidCallback onTap, onClear;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 6, 10),
          child: Row(children: [
            Icon(icon, color: palette.pale, size: 24),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(made ?? hint, style: TextStyle(color: made == null ? palette.pale : Colors.white, fontSize: 14, height: 1.3)),
              ]),
            ),
            SizedBox.square(
              dimension: 48,
              child: made == null
                  ? Icon(Icons.add, color: palette.pale, size: 24)
                  : IconButton(tooltip: s.clear, color: palette.pale, icon: const Icon(Icons.close), onPressed: onClear),
            ),
          ]),
        ),
      );
}

/// What has to be paid, for what, and how many links that is good for, or how
/// many are left of those paid for. Nothing for those who pay nothing, except the admin: they read what their customers pay.
class Bill extends StatelessWidget {
  const Bill(this.account, {super.key, required this.gifts, required this.s, required this.palette});
  final Account? account;

  /// Whether the greeting has anything that belongs to Pro.
  final bool gifts;
  final S s;
  final LovePalette palette;

  @override
  Widget build(BuildContext context) {
    final a = account;
    if (a == null) return const SizedBox();
    final left = a.left ?? 0;
    final note = TextStyle(color: palette.pale, fontSize: 14, height: 1.35);
    if (a.customers == null && (a.price == null || a.total(gifts: gifts) == 0)) {
      return left == 0 ? const SizedBox() : Padding(padding: const EdgeInsets.only(bottom: 14), child: Text(s.linksLeft(left), textAlign: TextAlign.center, style: note));
    }
    final (:link, :extras) = a.customers ?? (link: a.price, extras: a.extras);
    String cost(int? price) => price == null ? s.noPrice : price == 0 ? s.free : s.money(price);
    Widget row(String what, String price, {bool strong = false}) {
      final style = TextStyle(color: Colors.white, fontSize: strong ? 19 : 16, fontWeight: strong ? FontWeight.w700 : FontWeight.w400, height: 1.3);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(what, style: style)),
          Text(price, style: style),
        ]),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        left > 0 ? row(s.billLink, s.paid) : row(link == null || link == 0 ? s.billLink : s.billLinks(a.links), cost(link)),
        if (gifts) ...[
          row('Pro', cost(extras)),
          Divider(height: 13, thickness: 1, color: palette.pale.withValues(alpha: .3)),
          row(s.billTotal, cost((link ?? 0) + (extras ?? 0)), strong: true),
        ],
        const SizedBox(height: 4),
        Text(
            a.customers != null
                ? s.billForAdmin(priced: link != null, links: a.links)
                : [s.payFor(links: link == 0 ? null : a.links, gifts: gifts), if (left > 0) s.linksLeft(left)].join(' '),
            style: note),
      ]),
    );
  }
}
