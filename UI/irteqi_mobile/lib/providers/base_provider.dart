import 'package:flutter/foundation.dart';

import '../models/json_helpers.dart';
import 'api_client.dart';

/// Osnovni provider za čitanje: GET lista (pretraga + stranice) i GET po Id-u.
/// Svaki provider odgovara jednom kontroleru na API-ju.
abstract class BaseProvider<T> with ChangeNotifier {
  BaseProvider(this.api, this.endpoint);

  final ApiClient api;
  final String endpoint;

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
