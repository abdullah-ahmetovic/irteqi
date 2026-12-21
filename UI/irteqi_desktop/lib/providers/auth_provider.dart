import 'package:flutter/foundation.dart';

import '../models/enums.dart';
import '../models/user.dart';
import 'api_client.dart';

/// Prijava, odjava, profil i zaboravljena lozinka. Token postoji samo u memoriji dok je aplikacija otvorena.
class AuthProvider with ChangeNotifier {
  AuthProvider(this.api) {
    api.onUnauthorized = _sessionExpired;
  }

  final ApiClient api;
  User? _user;

  /// Poruka na ekranu za prijavu (npr. kad je prijava istekla).
  String? message;

  User? get user => _user;
  bool get isAdmin => _user?.roles.contains(Roles.admin) ?? false;
  bool get isTeacher => _user?.roles.contains(Roles.teacher) ?? false;

  Future<void> login(String username, String password) async {
    final json = await api.post('Auth/login', {'username': username, 'password': password, 'client': 'Desktop'});
    api.token = json['token'];
    _user = User.fromJson(json['user']);
    message = null;
    notifyListeners();
  }

  /// Odjava: API opoziva token, pa se više ne može koristiti.
  Future<void> logout() async {
    try {
      await api.post('Auth/logout');
    } on ApiException {
      // Korisnik se svakako odjavljuje iz aplikacije, i kad server nije dostupan.
    }
    _clear();
  }

  Future<void> forgotPassword(String email) => api.post('Auth/forgot-password', {'email': email});

  Future<void> resetPassword(String email, String code, String password, String confirm) => api.post(
        'Auth/reset-password',
        {'email': email, 'code': code, 'newPassword': password, 'newPasswordConfirm': confirm},
      );

  Future<void> updateProfile(Map<String, dynamic> request) async {
    _user = User.fromJson(await api.put('Users/me', body: request));
    notifyListeners();
  }

  Future<void> updateImage(UploadFile image) async {
    _user = User.fromJson(await api.sendForm('PUT', 'Users/${_user!.id}/image', {}, image));
    notifyListeners();
  }

  Future<void> changePassword(String oldPassword, String newPassword, String confirm) => api.put(
        'Users/me/password',
        body: {'oldPassword': oldPassword, 'newPassword': newPassword, 'newPasswordConfirm': confirm},
      );

  void _sessionExpired() {
    if (_user == null) return;
    message = 'Prijava je istekla. Prijavite se ponovo.';
    _clear();
  }

  void _clear() {
    api.token = null;
    _user = null;
    notifyListeners();
  }
}
