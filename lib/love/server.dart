import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'greeting.dart';
import 'web_bridge.dart';

/// A request the server turned down; [code] says why.
class ServerError implements Exception {
  const ServerError(this.code, [this.details = const {}]);
  final String code;
  final Map<String, dynamic> details;
}

/// A greeting on its way to becoming a link.
class Order {
  Order.fromJson(Map<String, dynamic> j)
      : id = j['id'] as int,
        name = j['name'] as String,
        status = j['status'] as String,
        price = j['price'] as int,
        card = j['card'] as String,
        holder = j['holder'] as String,
        link = j['link'] as String,
        invitation = j['invitation'] as String;
  final int id, price;

  /// `unpaid`, `review`, `rejected` or `done`. Only the last has a [link].
  /// The [invitation] is what it is sent with.
  final String name, status, card, holder, link, invitation;
}

/// What the user pays for a link, and the order they have not finished with.
class Account {
  Account.fromJson(Map<String, dynamic> j)
      : price = j['free'] == true ? 0 : j['price'] as int?,
        bouquet = j['bouquet'] as int?,
        roses = j['roses'] as int?,
        portrait = j['portrait'] as int?,
        order = j['order'] == null ? null : Order.fromJson(j['order'] as Map<String, dynamic>);
  final int? price;

  /// What a bouquet, a hundred and one roses or a portrait add to that; null
  /// while none are sold.
  final int? bouquet, roses, portrait;
  final Order? order;
}

abstract final class Server {
  /// Replaced in tests.
  static Future<String> Function(String method, String path, String? body) send = request;

  static final account = ValueNotifier<Account?>(null);

  static Future<Map<String, dynamic>> _call(String method, String path, [Object? body]) async {
    final int status;
    final Map<String, dynamic> json;
    try {
      final answer = await send(method, 'api/$path', body == null ? null : jsonEncode(body));
      final cut = answer.indexOf('\n');
      status = int.parse(answer.substring(0, cut));
      if (status == 413) throw const ServerError('too_large');
      json = jsonDecode(answer.substring(cut + 1)) as Map<String, dynamic>;
    } on ServerError {
      rethrow;
    } catch (_) {
      throw const ServerError('offline'); // no connection, or not our server that answered
    }
    if (status != 200) throw ServerError(json['error'] as String? ?? 'offline', json);
    return json;
  }

  /// Refreshes [account]; keeps the old one if that fails.
  static Future<void> loadAccount() async {
    try {
      account.value = Account.fromJson(await _call('GET', 'me'));
    } on ServerError catch (_) {}
  }

  static Future<Order> place(Greeting g) async => Order.fromJson(await _call('POST', 'orders', g.toJson()));
  static Future<Order> order(int id) async => Order.fromJson(await _call('GET', 'orders/$id'));

  /// Sends the file chosen with [pickReceipt].
  static Future<Order> sendReceipt(int id) async => Order.fromJson(await _call('POST', 'orders/$id/receipt'));

  static Future<Greeting> open(String token) async => Greeting.fromJson(await _call('GET', 'greetings/${Uri.encodeComponent(token)}'));

  /// Lets the sender know in the bot that the answer was "Yes", or of the thanks
  /// for a birthday. Nobody waits for this.
  static Future<void> sayYes(String token) async {
    try {
      await _call('POST', 'greetings/${Uri.encodeComponent(token)}/yes', const {});
    } on ServerError catch (_) {}
  }
}
