import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'greeting.dart';
import 'server.dart';
import 'strings.dart';
import 'ui.dart';
import 'web_bridge.dart';
import 'word_field.dart';

/// Takes a greeting, or an order made earlier, to its link: pay, send the
/// receipt, wait for approval. Those who need not pay get the link at once.
Future<void> showOrderSheet(BuildContext context, {Greeting? greeting, Order? order, required S s, required LovePalette palette}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Color.lerp(palette.dark, palette.mid, .3),
      constraints: const BoxConstraints(maxWidth: 520),
      builder: (_) => _OrderSheet(greeting: greeting, order: order, s: s, palette: palette),
    ).whenComplete(Server.loadAccount);

class _OrderSheet extends StatefulWidget {
  const _OrderSheet({this.greeting, this.order, required this.s, required this.palette});
  final Greeting? greeting;
  final Order? order;
  final S s;
  final LovePalette palette;
  @override
  State<_OrderSheet> createState() => _OrderSheetState();
}

class _OrderSheetState extends State<_OrderSheet> {
  S get s => widget.s;
  LovePalette get p => widget.palette;
  late Order? _order = widget.order;
  String? _problem;
  var _busy = false;
  late final Timer _poll;

  @override
  void initState() {
    super.initState();
    if (_order == null) _place();
    // The receipt may also arrive through the chat, so look even before it is sent.
    _poll = Timer.periodic(const Duration(seconds: 4), (_) => _refresh());
  }

  @override
  void dispose() {
    _poll.cancel();
    super.dispose();
  }

  Future<void> _try(Future<Order> Function() work) async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    Order? order;
    String? problem;
    try {
      order = await work();
    } on ServerError catch (e) {
      problem = e.code;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _order = order ?? _order;
      _problem = problem;
    });
  }

  Future<void> _place() => _try(() => Server.place(widget.greeting!));

  Future<void> _refresh() async {
    final order = _order;
    if (order == null || order.status == 'done' || _busy) return;
    try {
      final now = await Server.order(order.id);
      if (!mounted || _busy || now.status == _order!.status) return;
      setState(() {
        _order = now;
        _problem = null; // a receipt may have got through even if the answer did not
      });
    } on ServerError catch (_) {} // the next one may get through
  }

  Future<void> _sendReceipt({bool pdf = false}) async {
    if (_busy) return;
    final read = await pickReceipt(pdf: pdf);
    if (!mounted) return;
    if (!read) return setState(() => _problem = 'unreadable');
    await _try(() => Server.sendReceipt(_order!.id));
  }

  Widget _text(String text, {double size = 15, Color? color}) =>
      Text(text, textAlign: TextAlign.center, style: TextStyle(color: color ?? p.pale, fontSize: size, height: 1.4));

  /// What to do, in order.
  Widget _step(int n, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: p.accent),
            child: Text('$n', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.35))),
        ]),
      );

  Widget _title(String text) => Text(text, textAlign: TextAlign.center, style: serifStyle(34));

  Widget _box(String text, {double size = 14, int? maxLines}) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: p.dark, borderRadius: BorderRadius.circular(16), border: Border.all(color: p.pale.withValues(alpha: .35))),
        child: SelectableText(text, maxLines: maxLines, textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: size)),
      );

  Widget _sentNote() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(color: p.pale.withValues(alpha: .16), borderRadius: BorderRadius.circular(16)),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.check_circle, color: Colors.white, size: 22),
          const SizedBox(width: 10),
          Flexible(child: Text(s.sentToChat, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600))),
        ]),
      );

  /// Right where one has just pressed, or it would go unnoticed.
  Widget _warning(String text) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(color: p.pale, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Icon(Icons.error_outline_rounded, color: p.dark, size: 24),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: TextStyle(color: p.dark, fontSize: 15, height: 1.35, fontWeight: FontWeight.w600))),
        ]),
      );

  Widget _spinner() => Center(child: SizedBox.square(dimension: 44, child: CircularProgressIndicator(color: p.pale, strokeWidth: 3)));

  List<Widget> _content() {
    final order = _order;
    if (order == null) {
      if (_problem == null) return [const SizedBox(height: 40), _spinner(), const SizedBox(height: 40)];
      return [
        _text(s.problem(_problem!), size: 17, color: Colors.white),
        const SizedBox(height: 24),
        LoveButton(s.retry, palette: p, onTap: _place),
      ];
    }
    switch (order.status) {
      case 'done':
        return [
          _title(s.ready),
          if (order.sent) ...[const SizedBox(height: 14), _sentNote()],
          const SizedBox(height: 20),
          _box(order.link, maxLines: 2),
          const SizedBox(height: 10),
          _text(s.lasts, size: 14),
          if (order.left case final left?) ...[const SizedBox(height: 10), _text(s.linksLeft(left), color: Colors.white)],
          const SizedBox(height: 16),
          CopyButton(s.copy, text: order.link, s: s, palette: p),
          const SizedBox(height: 12),
          LoveButton(s.telegram, palette: p, outlined: true, icon: Icons.send, onTap: () => shareTelegram(order.link, order.invitation)),
        ];
      case 'review':
        return [
          _title(s.reviewTitle),
          const SizedBox(height: 28),
          _spinner(),
          const SizedBox(height: 28),
          _text(s.reviewHint),
        ];
      default:
        final problem = _problem != null ? s.problem(_problem!) : order.status == 'rejected' ? s.rejected : null;
        return [
          _title(s.payTitle),
          const SizedBox(height: 6),
          Text(s.money(order.price), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w700)),
          const SizedBox(height: 22),
          _step(1, s.payHint),
          _box(order.card, size: 21, maxLines: 1),
          const SizedBox(height: 8),
          _text(order.holder, color: Colors.white),
          const SizedBox(height: 14),
          CopyButton(s.copyCard, text: order.card.replaceAll(' ', ''), s: s, palette: p, outlined: true),
          const SizedBox(height: 24),
          _step(2, s.receiptHint),
          if (_busy) ...[
            const SizedBox(height: 14),
            _spinner(),
            const SizedBox(height: 14),
            _text(s.sending, size: 17, color: Colors.white),
          ] else ...[
            if (problem != null) _warning(problem),
            LoveButton(s.sendReceipt, palette: p, icon: Icons.add_photo_alternate_outlined, onTap: _sendReceipt),
            const SizedBox(height: 12),
            LoveButton(s.sendPdf, palette: p, outlined: true, icon: Icons.picture_as_pdf_outlined, onTap: () => _sendReceipt(pdf: true)),
          ],
          const SizedBox(height: 10),
          _text(s.receiptInChat, size: 14),
          const SizedBox(height: 24),
          _step(3, s.linkHint),
        ];
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: _content()),
        ),
      );
}

/// Copies [text] and says so on itself.
class CopyButton extends StatefulWidget {
  const CopyButton(this.label, {super.key, required this.text, required this.s, required this.palette, this.outlined = false});
  final String label, text;
  final S s;
  final LovePalette palette;
  final bool outlined;
  @override
  State<CopyButton> createState() => _CopyButtonState();
}

class _CopyButtonState extends State<CopyButton> {
  String? _status;

  Future<void> _copy() async {
    String status;
    try {
      await Clipboard.setData(ClipboardData(text: widget.text));
      status = widget.s.copied;
    } catch (_) {
      status = widget.s.copyFail;
    }
    if (mounted) setState(() => _status = status);
  }

  @override
  Widget build(BuildContext context) => LoveButton(_status ?? widget.label,
      palette: widget.palette, outlined: widget.outlined, icon: _status == widget.s.copied ? Icons.check : Icons.copy, onTap: _copy);
}
