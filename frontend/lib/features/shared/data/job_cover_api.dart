import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import '../../../core/config/api_config.dart';
import '../../auth/data/auth_api.dart';

class JobCoverApi {
  static const maxBytes = 2 * 1024 * 1024;
  static const _timeout = Duration(seconds: 25);

  static String? mimeFor(Uint8List bytes) {
    if (bytes.length >= 3 && bytes[0] == 255 && bytes[1] == 216 && bytes[2] == 255) return 'image/jpeg';
    if (bytes.length >= 8 && const [137, 80, 78, 71, 13, 10, 26, 10].asMap().entries.every((e) => bytes[e.key] == e.value)) return 'image/png';
    if (bytes.length >= 12 && String.fromCharCodes(bytes.take(4)) == 'RIFF' && String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP') return 'image/webp';
    return null;
  }

  Uri _uri(String id, {required bool mine}) => ApiConfig.uri('/api/jobs/${mine ? 'mine/' : ''}${Uri.encodeComponent(id)}/cover');
  Map<String, String> _headers(String? token) => {if (token != null) 'Authorization': 'Bearer $token'};

  void _check(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    String message = 'Không xử lý được ảnh (HTTP ${response.statusCode}).';
    try {
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      if (json is Map && json['message'] is String) message = json['message'] as String;
    } catch (_) {}
    throw ApiException(message);
  }

  Future<Uint8List?> getCover(String id, {String? token}) async {
    final response = await http.get(_uri(id, mine: token != null), headers: _headers(token)).timeout(_timeout);
    if (response.statusCode == 204) return null;
    _check(response);
    final bytes = response.bodyBytes;
    if (bytes.length > maxBytes || mimeFor(bytes) == null) throw const ApiException('Ảnh tin tuyển dụng không hợp lệ.');
    return bytes;
  }

  Future<void> upload({required String id, required String token, required Uint8List bytes}) async {
    final mime = mimeFor(bytes);
    if (mime == null || bytes.length > maxBytes) throw const ApiException('Chỉ nhận JPG, PNG, WebP tối đa 2 MB.');
    final response = await http.put(_uri(id, mine: true), headers: {..._headers(token), 'Content-Type': mime}, body: bytes).timeout(_timeout);
    _check(response);
  }

  Future<void> remove({required String id, required String token}) async {
    _check(await http.delete(_uri(id, mine: true), headers: _headers(token)).timeout(_timeout));
  }
}
