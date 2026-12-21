import 'package:flutter/foundation.dart';

import '../models/json_helpers.dart';
import 'api_client.dart';

/// Osnovni provider za čitanje: GET lista (pretraga + stranice) i GET po Id-u.
/// Svaki provider odgovara jednom kontroleru na API-ju.
abstract class BaseProvider<T> with ChangeNotifier {
  BaseProvider(this.api, this.endpoint);

  final ApiClient api;
  final String endpoint;

  /// Broj dodanih zapisa; tabela se poslije dodavanja vraća na prvu stranicu, gdje je novi zapis na vrhu.
  int insertCount = 0;

  T fromJson(Map<String, dynamic> json);

  Future<SearchResult<T>> get({Map<String, dynamic>? filter, int page = 0, int pageSize = 10}) async {
    final json = await api.get(endpoint, query: {...?filter, 'page': page, 'pageSize': pageSize});
    final items = mapList(json['resultList'], fromJson);
    return SearchResult(items, json['count'] ?? items.length);
  }

  /// Svi zapisi za padajuće liste (najviše 100 po zahtjevu).
  Future<List<T>> getAll({Map<String, dynamic>? filter}) async {
    final all = <T>[];
    for (var page = 0;; page++) {
      final result = await get(filter: filter, page: page, pageSize: 100);
      all.addAll(result.items);
      if (result.items.isEmpty || all.length >= result.count) return all;
    }
  }

  Future<T> getById(int id) async => fromJson(await api.get('$endpoint/$id'));
}

/// Provider sa dodavanjem, izmjenom i brisanjem.
abstract class BaseCrudProvider<T> extends BaseProvider<T> {
  BaseCrudProvider(super.api, super.endpoint);

  Future<T> insert(Map<String, dynamic> request) async {
    final result = fromJson(await api.post(endpoint, request));
    insertCount++;
    notifyListeners();
    return result;
  }

  Future<T> update(int id, Map<String, dynamic> request) async {
    final result = fromJson(await api.put('$endpoint/$id', body: request));
    notifyListeners();
    return result;
  }

  Future<void> delete(int id) async {
    await api.delete('$endpoint/$id');
    notifyListeners();
  }
}
