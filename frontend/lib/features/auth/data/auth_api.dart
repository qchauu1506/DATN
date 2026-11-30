
import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';

class ApiException implements Exception {
  final String message;

  const ApiException(this.message);

  @override
  String toString() => message;
}

class AuthSession {
  final String accessToken;
  final String role;
  final String fullName;
  final String email;

  const AuthSession({
    required this.accessToken,
    required this.role,
    required this.fullName,
    required this.email,
  });

  Map<String, dynamic> toJson() => {
        'accessToken': accessToken,
        'role': role,
        'fullName': fullName,
        'email': email,
      };

  factory AuthSession.fromJson(
    Map<String, dynamic> json,
  ) {
    final token = json['accessToken']?.toString() ?? '';
    final role = json['role']?.toString() ?? '';

    if (token.isEmpty ||
        !['candidate', 'recruiter', 'admin']
            .contains(role)) {
      throw const ApiException(
        'Thông tin phiên đăng nhập không hợp lệ.',
      );
    }

    return AuthSession(
      accessToken: token,
      role: role,
      fullName: json['fullName']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
    );
  }
}

class AuthApi {
  static const _timeout = Duration(seconds: 15);

  Future<http.Response> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    try {
      return await http
          .post(
            ApiConfig.uri(path),
            headers: {
              'Content-Type': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(_timeout);
    } on TimeoutException {
      throw const ApiException(
        'Kết nối quá thời gian. Hãy thử lại.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Không kết nối được Backend.',
      );
    }
  }

  Map<String, dynamic> _read(
    http.Response response,
  ) {
    Map<String, dynamic> json;

    try {
      final value = jsonDecode(
        utf8.decode(response.bodyBytes),
      );

      if (value is! Map<String, dynamic>) {
        throw const FormatException();
      }

      json = value;
    } on FormatException {
      throw const ApiException(
        'Phản hồi từ Backend không hợp lệ.',
      );
    }

    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        json['success'] == false) {
      throw ApiException(
        json['message']?.toString() ??
            'Yêu cầu không thành công.',
      );
    }

    return json;
  }

  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final response = await _post(
      '/api/auth/login',
      {
        'email': email.trim().toLowerCase(),
        'password': password,
      },
    );

    final json = _read(response);
    final data = json['data'];

    if (data is! Map<String, dynamic>) {
      throw const ApiException(
        'Backend không trả dữ liệu đăng nhập.',
      );
    }

    final user = data['user'];

    if (user is! Map<String, dynamic>) {
      throw const ApiException(
        'Backend không trả thông tin tài khoản.',
      );
    }

    return AuthSession.fromJson({
      'accessToken': data['accessToken'],
      'role': user['role'],
      'fullName': user['fullName'],
      'email': user['email'],
    });
  }

  Future<void> register({
    required String fullName,
    required String email,
    required String password,
    required String role,
  }) async {
    if (!['candidate', 'recruiter'].contains(role)) {
      throw const ApiException('Vai trò không hợp lệ.');
    }

    final response = await _post(
      '/api/auth/register',
      {
        'fullName': fullName.trim(),
        'email': email.trim().toLowerCase(),
        'password': password,
        'role': role,
      },
    );

    _read(response);
  }

  Future<bool> validateToken(String token) async {
    try {
      final response = await http
          .get(
            ApiConfig.uri('/api/account/me'),
            headers: {
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(_timeout);

      if (response.statusCode == 401 ||
          response.statusCode == 403) {
        return false;
      }

      if (response.statusCode == 200) {
        return _read(response)['success'] == true;
      }

      throw const ApiException(
        'Không thể kiểm tra phiên đăng nhập.',
      );
    } on TimeoutException {
      throw const ApiException(
        'Không thể kết nối Backend.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Không thể kết nối Backend.',
      );
    }
  }
}
