import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:signalr_netcore/signalr_client.dart';

import '../models/news.dart';
import '../utils/config.dart';
import 'api_client.dart';
import 'auth_provider.dart';
import 'base_provider.dart';

/// Notifikacije i broj nepročitanih na zvoncetu. SignalR javlja kad stigne nova notifikacija,
/// pa se zvonce i otvoreni ekran osvježe sami.
class NotificationProvider extends BaseProvider<AppNotification> {
  NotificationProvider(this._auth) : super(_auth.api, 'Notifications') {
    _auth.addListener(_onAuthChanged);
  }

  final AuthProvider _auth;
  HubConnection? _connection;
  int? _connectedUserId;

  int unreadCount = 0;

  @override
  AppNotification fromJson(Map<String, dynamic> json) => AppNotification.fromJson(json);

  Future<void> markRead(int id) async {
    await api.put('$endpoint/$id/read');
    await refreshCounter();
  }

  Future<void> markAllRead() async {
    await api.put('$endpoint/read-all');
    await refreshCounter();
  }

  Future<void> refreshCounter() async {
    if (_auth.user == null) return;
    try {
      unreadCount = await api.get('$endpoint/unread-count');
      notifyListeners();
    } on ApiException catch (error) {
      // Broj na zvoncetu nije presudan za rad ekrana; osvježit će se pri sljedećoj promjeni.
      debugPrint('Broj notifikacija nije osvježen: $error');
    }
  }

  void _onAuthChanged() {
    final userId = _auth.user?.id;
    if (userId == _connectedUserId) return;
    _connectedUserId = userId;
    unawaited(_reconnect());
  }

  Future<void> _reconnect() async {
    final old = _connection;
    _connection = null;
    await old?.stop();
    if (_auth.user == null) {
      unreadCount = 0;
      return;
    }

    await refreshCounter();
    final connection = HubConnectionBuilder()
        .withUrl('${Config.apiBaseUrl}/hubs/notifications',
            options: HttpConnectionOptions(accessTokenFactory: () async => api.token ?? ''))
        .withAutomaticReconnect()
        .build();
    connection.on('notificationsChanged', (_) => refreshCounter());
    // Dok veze nije bilo, nešto je moglo stići, pa se poslije ponovnog spajanja sve osvježava.
    connection.onreconnected(({connectionId}) => refreshCounter());
    connection.onclose(({error}) {
      if (identical(_connection, connection)) unawaited(_start(connection));
    });
    _connection = connection;
    await _start(connection);
  }

  /// Ako server nije dostupan, spajanje se ponavlja dok ne uspije ili dok se korisnik ne odjavi.
  Future<void> _start(HubConnection connection) async {
    for (var first = true; identical(_connection, connection); first = false) {
      try {
        await connection.start();
        if (!first) await refreshCounter();
        return;
      } catch (error) {
        debugPrint('SignalR veza nije uspostavljena: $error');
        await Future<void>.delayed(const Duration(seconds: 10));
      }
    }
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    final connection = _connection;
    _connection = null;
    unawaited(connection?.stop());
    super.dispose();
  }
}
