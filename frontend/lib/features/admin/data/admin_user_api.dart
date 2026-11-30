import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';

class AdminUserApiException implements Exception {
  final String message;
  const AdminUserApiException(this.message);

  @override
  String toString() => message;
}

class AdminManagedUser {
  final String id;
  final String fullName;
  final String email;
  final String role;
  final String status;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String phone;

  const AdminManagedUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    required this.phone,
  });

  static String _string(dynamic value) => value?.toString() ?? '';

  factory AdminManagedUser.fromJson(Map<String, dynamic> json) {
    return AdminManagedUser(
      id: _string(json['id'] ?? json['_id']),
      fullName: _string(json['fullName']),
      email: _string(json['email']),
      role: _string(json['role']),
      status: _string(json['status']),
      createdAt: DateTime.tryParse(_string(json['createdAt'] ?? json['registeredAt'])),
      updatedAt: DateTime.tryParse(_string(json['updatedAt'])),
      phone: _string(json['phone']),
    );
  }

  AdminManagedUser withMetadata(Map<String, dynamic> json) {
    return AdminManagedUser(
      id: id,
      fullName: fullName,
      email: email,
      role: role,
      status: status,
      createdAt: createdAt ?? DateTime.tryParse(_string(json['createdAt'])),
      updatedAt: updatedAt ?? DateTime.tryParse(_string(json['updatedAt'])),
      phone: phone.isNotEmpty ? phone : _string(json['phone']),
    );
  }

  String get roleLabel => switch (role) {
        'candidate' => 'Ứng viên',
        'recruiter' => 'Nhà tuyển dụng',
        'admin' => 'Quản trị viên',
        _ => role,
      };

  String get statusLabel => switch (status) {
        'active' => 'Đang hoạt động',
        'suspended' => 'Đã khóa',
        _ => status,
      };
}

// Bản chi tiết mở rộng: chỉ gồm các trường Backend Admin được phép đọc.
class AdminUserInsights {
  final AdminManagedUser user;
  final Map<String, dynamic> profile;
  final Map<String, dynamic> company;
  final Map<String, dynamic> activity;

  const AdminUserInsights({
    required this.user,
    required this.profile,
    required this.company,
    required this.activity,
  });

  static Map<String, dynamic> _map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  factory AdminUserInsights.fromJson(Map<String, dynamic> json) {
    return AdminUserInsights(
      user: AdminManagedUser.fromJson(_map(json['user'])),
      profile: _map(json['profile']),
      company: _map(json['company']),
      activity: _map(json['activity']),
    );
  }
}

class AdminUserPage {
  final List<AdminManagedUser> users;
  final int page;
  final int total;
  final int totalPages;

  const AdminUserPage({
    required this.users,
    required this.page,
    required this.total,
    required this.totalPages,
  });
}

class AdminUserApi {
  final String accessToken;
  const AdminUserApi(this.accessToken);

  static const _path = '/api/admin/users';
  static const _timeout = Duration(seconds: 25);

  Map<String, String> get _headers => {
        'Authorization': 'Bearer $accessToken',
        'Accept': 'application/json',
      };

  Future<Map<String, dynamic>> _decode(http.Response response) async {
    Map<String, dynamic> payload;
    try {
      final result = jsonDecode(utf8.decode(response.bodyBytes));
      if (result is! Map) {
        throw const FormatException('JSON root is not an object');
      }
      payload = Map<String, dynamic>.from(result);
    } on FormatException {
      throw const AdminUserApiException('Backend trả về JSON không hợp lệ.');
    }

    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        payload['success'] == false) {
      throw AdminUserApiException(
        payload['message']?.toString() ??
            'Yêu cầu thất bại (HTTP ${response.statusCode}).',
      );
    }
    return payload;
  }

  Future<http.Response> _send(Future<http.Response> Function() action) async {
    try {
      return await action().timeout(_timeout);
    } on TimeoutException {
      throw const AdminUserApiException(
        'Yêu cầu quá thời gian. Hãy tải lại trước khi thử tiếp.',
      );
    } on http.ClientException {
      throw const AdminUserApiException('Không kết nối được Backend.');
    }
  }

  // GET /api/admin/users?page=1&limit=10&keyword=&role=&status=
  Future<AdminUserPage> getUsers({
    int page = 1,
    int limit = 10,
    String keyword = '',
    String role = '',
    String status = '',
  }) async {
    final params = <String, String>{
      'page': '$page',
      'limit': '$limit',
      if (keyword.trim().isNotEmpty) 'keyword': keyword.trim(),
      if (role.isNotEmpty) 'role': role,
      if (status.isNotEmpty) 'status': status,
    };
    final path = '$_path?${Uri(queryParameters: params).query}';
    final response = await _send(() => http.get(
          ApiConfig.uri(path),
          headers: _headers,
        ));
    final result = await _decode(response);
    final rawData = result['data'];
    if (rawData is! Map || rawData['users'] is! List) {
      throw const AdminUserApiException('Danh sách người dùng không hợp lệ.');
    }
    final data = Map<String, dynamic>.from(rawData);
    final rawUsers = data['users'] as List;
    final rawPage = data['pagination'];
    final pagination = rawPage is Map
        ? Map<String, dynamic>.from(rawPage)
        : <String, dynamic>{};

    int readInt(dynamic value, int fallback) =>
        value is num ? value.toInt() : int.tryParse('$value') ?? fallback;

    var users = rawUsers
        .whereType<Map>()
        .map((item) => AdminManagedUser.fromJson(Map<String, dynamic>.from(item)))
        .toList();

    // Bản API Admin cũ có thể chưa trả createdAt ở danh sách.
    // Lấy bổ sung theo lô thay vì gọi một request cho từng tài khoản.
    if (users.any((user) => user.createdAt == null) && users.isNotEmpty) {
      final ids = users.map((user) => user.id).where((id) => id.isNotEmpty).toList();
      if (ids.isNotEmpty) {
        final query = Uri(queryParameters: {'ids': ids.join(',')}).query;
        final summaryResponse = await _send(() => http.get(
              ApiConfig.uri('/api/admin/user-insights/summaries?$query'),
              headers: _headers,
            ));
        final summaryJson = await _decode(summaryResponse);
        final summaryData = summaryJson['data'];
        final rawSummaries = summaryData is Map ? summaryData['summaries'] : null;
        if (rawSummaries is List) {
          final metadata = <String, Map<String, dynamic>>{};
          for (final entry in rawSummaries.whereType<Map>()) {
            final item = Map<String, dynamic>.from(entry);
            final id = item['id']?.toString() ?? '';
            if (id.isNotEmpty) metadata[id] = item;
          }
          users = users.map((user) {
            final item = metadata[user.id];
            return item == null ? user : user.withMetadata(item);
          }).toList();
        }
      }
    }

    return AdminUserPage(
      users: users,
      page: readInt(pagination['page'], page),
      total: readInt(pagination['total'], rawUsers.length),
      totalPages: readInt(pagination['totalPages'], 0),
    );
  }

  // GET /api/admin/users/:id
  Future<AdminManagedUser> getUser(String id) async {
    final response = await _send(() => http.get(
          ApiConfig.uri('$_path/${Uri.encodeComponent(id)}'),
          headers: _headers,
        ));
    final result = await _decode(response);
    final rawData = result['data'];
    if (rawData is! Map || rawData['user'] is! Map) {
      throw const AdminUserApiException('Chi tiết tài khoản không hợp lệ.');
    }
    return AdminManagedUser.fromJson(
      Map<String, dynamic>.from(rawData['user'] as Map),
    );
  }

  // GET /api/admin/user-insights/:id
  // Hồ sơ chi tiết bổ sung, không thay route quản trị tài khoản hiện tại.
  Future<AdminUserInsights> getInsights(String id) async {
    final response = await _send(() => http.get(
          ApiConfig.uri('/api/admin/user-insights/${Uri.encodeComponent(id)}'),
          headers: _headers,
        ));
    final result = await _decode(response);
    final rawData = result['data'];
    if (rawData is! Map || rawData['user'] is! Map) {
      throw const AdminUserApiException('Chi tiết người dùng không hợp lệ.');
    }
    return AdminUserInsights.fromJson(Map<String, dynamic>.from(rawData));
  }

  // GET /api/admin/user-insights/:id/avatar
  // Chỉ 404 có thông báo "Chưa có ảnh đại diện" mới là chưa đặt avatar.
  Future<Uint8List?> getAvatar(String id) async {
    final response = await _send(() => http.get(
          ApiConfig.uri('/api/admin/user-insights/${Uri.encodeComponent(id)}/avatar'),
          headers: _headers,
        ));
    if (response.statusCode == 404) {
      // Không coi mọi lỗi 404 là "chưa có ảnh": route chưa đăng ký
      // cũng trả 404 và trước đây bị che, khiến Admin chỉ thấy icon.
      String? reason;
      try {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is Map) reason = decoded['message']?.toString();
      } catch (_) {
        // Trang 404 có thể trả HTML hoặc văn bản.
      }
      if (reason != null &&
          (reason.toLowerCase().contains('chưa có ảnh') ||
           reason.toLowerCase().contains('chua co anh'))) {
        return null;
      }
      throw AdminUserApiException(
        'API ảnh đại diện trả 404 (${reason ?? 'không tìm thấy đường dẫn'}). '
        'Kiểm tra route /api/admin/user-insights/:id/avatar và mã người dùng.',
      );
    }
    if (response.statusCode != 200) {
      await _decode(response);
      throw AdminUserApiException('Không tải được avatar (HTTP ${response.statusCode}).');
    }
    final type = (response.headers['content-type'] ?? '').toLowerCase();
    if (!type.startsWith('image/')) {
      throw const AdminUserApiException('Dữ liệu avatar không phải ảnh.');
    }
    if (response.bodyBytes.isEmpty) {
      throw const AdminUserApiException('Ảnh đại diện trả về dữ liệu rỗng.');
    }
    return response.bodyBytes;
  }

  // PATCH /api/admin/users/:id/status body {status: active | suspended}
  Future<AdminManagedUser> updateStatus(String id, String nextStatus) async {
    if (nextStatus != 'active' && nextStatus != 'suspended') {
      throw const AdminUserApiException('Trạng thái không hợp lệ.');
    }
    final response = await _send(() => http.patch(
          ApiConfig.uri('$_path/${Uri.encodeComponent(id)}/status'),
          headers: {..._headers, 'Content-Type': 'application/json'},
          body: jsonEncode({'status': nextStatus}),
        ));
    final result = await _decode(response);
    final rawData = result['data'];
    if (rawData is! Map || rawData['user'] is! Map) {
      throw const AdminUserApiException('Kết quả cập nhật không hợp lệ.');
    }
    return AdminManagedUser.fromJson(
      Map<String, dynamic>.from(rawData['user'] as Map),
    );
  }
}
