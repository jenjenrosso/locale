import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/city.dart';

class CitiesRepository {
  CitiesRepository(this._client);

  final SupabaseClient _client;

  Future<List<City>> fetchCities() async {
    final rows = await _client
        .from('cities')
        .select()
        .order('sort_order', ascending: true)
        .order('name', ascending: true);

    return (rows as List<dynamic>)
        .map((row) => City.fromJson(Map<String, dynamic>.from(row as Map)))
        .toList();
  }
}
