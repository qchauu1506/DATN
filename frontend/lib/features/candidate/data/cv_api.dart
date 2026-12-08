import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../../../core/config/api_config.dart';
import '../../auth/data/auth_api.dart';
import 'cv_model.dart';

class CvApi {
  static const _timeout = Duration(seconds: 30);

  Map<String, dynamic> _read(
    http.Response response,
  ) {
    try {
      final decoded = jsonDecode(
        utf8.decode(response.bodyBytes),
      );

      if (decoded is! Map) {
        throw const FormatException();
      }

      final json =
          Map<String, dynamic>.from(decoded);

      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          json['success'] == false) {
        throw ApiException(
          json['message']?.toString() ??
              'Không thể xử lý CV.',
        );
      }

      return json;
    } on FormatException {
      throw const ApiException(
        'Phản hồi CV từ Backend không hợp lệ.',
      );
    }
  }

  Map<String, String> _headers(String token) => {
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      };

  // ======================================
  // DANH SÁCH CV
  // ======================================

  Future<List<CvModel>> getCvs(
    String token,
  ) async {
    try {
      final response = await http
          .get(
            ApiConfig.uri('/api/cvs'),
            headers: _headers(token),
          )
          .timeout(_timeout);

      final json = _read(response);
      final data = json['data'];

      dynamic rawList;

      if (data is List) {
        rawList = data;
      } else if (data is Map) {
        rawList =
            data['cvs'] ?? data['items'];
      }

      if (rawList is! List) {
        throw const ApiException(
          'Backend không trả về danh sách CV.',
        );
      }

      return rawList
          .map((item) => CvModel.fromJson(item))
          .toList();
    } on TimeoutException {
      throw const ApiException(
        'Tải CV quá thời gian.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Không thể kết nối Backend.',
      );
    } on FormatException {
      throw const ApiException(
        'Dữ liệu CV chưa đúng định dạng.',
      );
    }
  }

  // ======================================
  // UPLOAD PDF
  // GIỮ NGUYÊN HÀM CŨ
  // ======================================

  Future<void> uploadCv({
    required String token,
    required String title,
    required String fileName,
    required Uint8List bytes,
  }) async {
    await uploadCvAndGetId(
      token: token,
      title: title,
      fileName: fileName,
      bytes: bytes,
    );
  }

  // ======================================
  // UPLOAD PDF VÀ LẤY ID CV
  // HÀM BỔ SUNG MỚI
  // ======================================

  Future<String?> uploadCvAndGetId({
    required String token,
    required String title,
    required String fileName,
    required Uint8List bytes,
  }) async {
    if (title.trim().isEmpty) {
      throw const ApiException(
        'Vui lòng nhập tên CV.',
      );
    }

    if (!fileName.toLowerCase().endsWith('.pdf')) {
      throw const ApiException(
        'Chỉ hỗ trợ file PDF.',
      );
    }

    if (bytes.isEmpty ||
        bytes.length > 5 * 1024 * 1024) {
      throw const ApiException(
        'PDF phải có dung lượng từ 1 byte đến 5 MB.',
      );
    }

    // Kiểm tra chữ ký PDF cơ bản.
    if (bytes.length < 5 ||
        String.fromCharCodes(bytes.take(5)) != '%PDF-') {
      throw const ApiException(
        'File được chọn không phải PDF hợp lệ.',
      );
    }

    final request = http.MultipartRequest(
      'POST',
      ApiConfig.uri('/api/cvs'),
    );

    request.headers.addAll(_headers(token));

    request.fields['title'] = title.trim();

    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: fileName,
        contentType: MediaType(
          'application',
          'pdf',
        ),
      ),
    );

    try {
      final streamed = await request
          .send()
          .timeout(_timeout);

      final response = await http.Response
          .fromStream(streamed)
          .timeout(_timeout);

      final json = _read(response);

      // Tìm ID của CV vừa được Backend tạo.
      final data = json['data'];

      dynamic rawCv;

      if (data is Map) {
        rawCv = data['cv'] ?? data;
      }

      rawCv ??= json['cv'];

      if (rawCv is Map) {
        final id = rawCv['id'] ??
            rawCv['_id'] ??
            rawCv['cvId'];

        if (id is String && id.trim().isNotEmpty) {
          return id.trim();
        }
      }

      final id = json['cvId'] ?? json['id'];

      if (id is String && id.trim().isNotEmpty) {
        return id.trim();
      }

      // Upload thành công nhưng Backend không trả ID.
      // Màn hình ứng tuyển sẽ tải lại danh sách CV
      // và cho người dùng chọn thủ công.
      return null;
    } on TimeoutException {
      throw const ApiException(
        'Tải CV lên quá thời gian. '
        'Hãy kiểm tra kho CV trước khi tải lại.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Không thể kết nối Backend.',
      );
    }
  }

  // ======================================
  // ĐỔI TÊN CV
  // ======================================

  Future<void> renameCv({
    required String token,
    required String cvId,
    required String title,
  }) async {
    try {
      final response = await http
          .patch(
            ApiConfig.uri('/api/cvs/$cvId'),
            headers: {
              ..._headers(token),
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'title': title.trim(),
            }),
          )
          .timeout(_timeout);

      _read(response);
    } on TimeoutException {
      throw const ApiException(
        'Đổi tên CV quá thời gian.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Không thể kết nối Backend.',
      );
    }
  }

  // ======================================
  // XÓA CV
  // ======================================

  Future<void> deleteCv({
    required String token,
    required String cvId,
  }) async {
    try {
      final response = await http
          .delete(
            ApiConfig.uri('/api/cvs/$cvId'),
            headers: _headers(token),
          )
          .timeout(_timeout);

      _read(response);
    } on TimeoutException {
      throw const ApiException(
        'Xóa CV quá thời gian.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Không thể kết nối Backend.',
      );
    }
  }

  // ======================================
  // LẤY NỘI DUNG PDF ĐÃ TẢI LÊN
  // ======================================

  Future<Uint8List> getCvPdf({
    required String token,
    required String cvId,
  }) async {
    try {
      final response = await http
          .get(
            ApiConfig.uri(
              '/api/cvs/${Uri.encodeComponent(cvId)}/download',
            ),
            headers: _headers(token),
          )
          .timeout(_timeout);

      if (response.statusCode == 401 ||
          response.statusCode == 403) {
        throw const ApiException(
          'Bạn không có quyền xem tài liệu này.',
        );
      }

      if (response.statusCode == 404) {
        throw const ApiException(
          'Không tìm thấy PDF hoặc Backend '
          'chưa hỗ trợ API xem CV.',
        );
      }

      if (response.statusCode < 200 ||
          response.statusCode >= 300) {
        throw ApiException(
          'Không thể tải PDF '
          '(HTTP ${response.statusCode}).',
        );
      }

      final bytes = response.bodyBytes;

      if (bytes.length < 5 ||
          String.fromCharCodes(bytes.take(5)) !=
              '%PDF-') {
        throw const ApiException(
          'Backend chưa trả về nội dung file PDF.',
        );
      }

      return bytes;
    } on TimeoutException {
      throw const ApiException(
        'Tải PDF quá thời gian.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Không thể kết nối Backend.',
      );
    }
  }
}