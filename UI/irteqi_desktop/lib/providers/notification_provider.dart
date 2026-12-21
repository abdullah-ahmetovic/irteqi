import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:signalr_netcore/signalr_client.dart';

import '../models/json_helpers.dart';
import '../models/enums.dart';
import '../models/news.dart';
import '../utils/config.dart';
import 'auth_provider.dart';
import 'base_provider.dart';

/// Notifikacije i brojači u meniju. SignalR javlja kad stigne nova notifikacija,
/// pa se brojevi osvježavaju bez ručnog osvježavanja ekrana.
class NotificationProvider extends BaseProvider<AppNotification> {
  NotificationProvider(this._auth) : super(_auth.api, 'Notifications') {
    _auth.addListener(_onAuthChanged);
  }

  final AuthProvider _auth;
  HubConnection? _connection;
  int? _connectedUserId;

  int unreadCount = 0;
  int pendingSubmissions = 0;
  int pendingAppointments = 0;
  int pendingEnrollments = 0;

  @override
  AppNotification fromJson(Map<String, dynamic> json) => AppNotification.fromJson(json);

  Future<void> markRead(int id) async {
    await api.put('$endpoint/$id/read');
    await refreshCounters();
  }

  Future<void> markAllRead() async {
    await api.put('$endpoint/read-all');
    await refreshCounters();
  }

  /// Broj nepročitanih notifikacija i onoga što čeka na korisnika (značke u meniju).
  Future<void> refreshCounters() async {
    final user = _auth.user;
    if (user == null) return;
    try {
      unreadCount = await api.get('$endpoint/unread-count');
      if (_auth.isTeacher) {
        pendingSubmissions = await _count('Submissions', {'onlyPending': true});
        pendingAppointments = await _count('Appointments', {'status': AppointmentStatus.pending.apiName, 'upcoming': true});
      }
      if (_auth.isAdmin) {
        pendingEnrollments = await _count('Enrollments', {'status': EnrollmentStatus.pending.apiName});
      }
      notifyListeners();
    } catch (error) {
      // Brojači nisu presudni za rad ekrana; osvježit će se pri sljedećoj promjeni.
      debugPrint('Brojači nisu osvježeni: $error');
    }
  }

  Future<int> _count(String path, Map<String, dynamic> filter) async =>
      (await api.get(path, query: {...filter, 'pageSize': 1}))['count'];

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
      unreadCount = pendingSubmissions = pendingAppointments = pendingEnrollments = 0;
      return;
    }

    await refreshCounters();
    final connection = HubConnectionBuilder()
        .withUrl('${Config.apiBaseUrl}/hubs/notifications',
            options: HttpConnectionOptions(accessTokenFactory: () async => api.token ?? ''))
        .withAutomaticReconnect()
        .build();
    connection.on('notificationsChanged', (_) => refreshCounters());
    // Dok veze nije bilo, nešto je moglo stići, pa se poslije ponovnog spajanja brojači osvježavaju.
    connection.onreconnected(({connectionId}) => refreshCounters());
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
        if (!first) await refreshCounters();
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
