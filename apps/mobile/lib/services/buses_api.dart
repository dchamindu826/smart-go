import 'dart:convert';
import 'dart:io';

import 'live_service.dart';

/// Reads GET /api/buses: buses that sent a position in the last minute.
Future<List<BusPosition>> fetchLiveBuses(String serverUrl) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final request = await client.getUrl(Uri.parse('$serverUrl/api/buses'));
    final response = await request.close().timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) return const [];
    final body = await response.transform(utf8.decoder).join();
    final data = jsonDecode(body);
    final list = data is Map ? data['buses'] : null;
    if (list is! List) return const [];
    return list.map(BusPosition.fromJson).whereType<BusPosition>().toList();
  } catch (_) {
    return const [];
  } finally {
    client.close(force: true);
  }
}
