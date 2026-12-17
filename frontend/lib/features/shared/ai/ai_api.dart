import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../../../core/config/api_config.dart';
import '../../auth/data/auth_api.dart';

class AiApi {
  const AiApi(this.token);

  final String token;

  static const _readTimeout = Duration(seconds: 20);

  static const _aiTimeout = Duration(seconds: 150);

  static const maxCvBytes = 5 * 1024 * 1024;

  // =====================================
  // 1. COMMON HEADERS
  // =====================================

  Map<String, String> get _headers => {
    'Authorization': 'Bearer $token',
    'Accept': 'application/json',
  };

  Map<String, String> get _jsonHeaders => {
    ..._headers,
    'Content-Type': 'application/json',
  };

  // =====================================
  // 2. BUILD URI
  // =====================================

  Uri _uri(String path, {Map<String, String>? query}) {
    final normalized = path.startsWith('/') ? path.substring(1) : path;

    final uri = ApiConfig.uri('/api/ai/$normalized');

    if (query == null || query.isEmpty) {
      return uri;
    }

    return uri.replace(queryParameters: query);
  }

  // =====================================
  // 3. READ RESPONSE
  // =====================================

  Map<String, dynamic> _readResponse(http.Response response) {
    Map<String, dynamic>? json;

    try {
      final value = jsonDecode(utf8.decode(response.bodyBytes));

      if (value is Map<String, dynamic>) {
        json = value;
      }
    } on FormatException {
      json = null;
    }

    final status = response.statusCode;

    final serverMessage = json?['message']?.toString().trim();

    if (status == 401) {
      throw const ApiException(
        'Phiên đăng nhập đã hết hạn. '
        'Vui lòng đăng nhập lại.',
      );
    }

    if (status == 403) {
      throw const ApiException(
        'Bạn không có quyền thực hiện '
        'chức năng này.',
      );
    }

    if (status == 413) {
      throw ApiException(
        serverMessage ??
            'Dung lượng dữ liệu vượt quá '
                'giới hạn cho phép.',
      );
    }

    if (status == 429) {
      throw ApiException(
        serverMessage ??
            'Hệ thống đang bận. '
                'Vui lòng thử lại sau.',
      );
    }

    if (status == 504) {
      throw const ApiException(
        'Yêu cầu xử lý quá thời gian cho phép. '
        'Vui lòng kiểm tra lịch sử trước '
        'khi thử lại.',
      );
    }

    if (status < 200 || status >= 300) {
      throw ApiException(
        status == 502
            ? 'Không thể hoàn tất yêu cầu. Vui lòng thử lại.'
            : serverMessage != null && serverMessage.isNotEmpty
            ? serverMessage
            : 'Không thể xử lý yêu cầu.',
      );
    }

    if (json == null) {
      throw const ApiException('Phản hồi từ máy chủ không hợp lệ.');
    }

    if (json['success'] != true) {
      throw ApiException(serverMessage ?? 'Yêu cầu không thành công.');
    }

    return json;
  }

  // =====================================
  // 4. EXECUTE HTTP REQUEST
  // =====================================

  Future<Map<String, dynamic>> _execute(
    Future<http.Response> Function(http.Client client) action, {
    Duration timeout = _readTimeout,
  }) async {
    final client = http.Client();

    try {
      final response = await action(client).timeout(timeout);

      return _readResponse(response);
    } on TimeoutException {
      throw const ApiException(
        'Quá thời gian chờ phản hồi. '
        'Vui lòng kiểm tra lịch sử '
        'trước khi gửi lại yêu cầu.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Không thể kết nối máy chủ. '
        'Vui lòng kiểm tra kết nối mạng.',
      );
    } finally {
      client.close();
    }
  }

  // =====================================
  // 5. GET REQUEST
  // =====================================

  Future<Map<String, dynamic>> get(String path, {Map<String, String>? query}) {
    return _execute(
      (client) => client.get(_uri(path, query: query), headers: _headers),
    );
  }

  // =====================================
  // 6. POST REQUEST
  // =====================================

  Future<Map<String, dynamic>> post(
    String path,
    Map<String, dynamic> body, {
    Duration timeout = _aiTimeout,
  }) {
    return _execute(
      (client) => client.post(
        _uri(path),
        headers: _jsonHeaders,
        body: jsonEncode(body),
      ),
      timeout: timeout,
    );
  }

  // =====================================
  // 7. PATCH REQUEST
  // =====================================

  Future<Map<String, dynamic>> patch(String path, Map<String, dynamic> body) {
    return _execute(
      (client) => client.patch(
        _uri(path),
        headers: _jsonHeaders,
        body: jsonEncode(body),
      ),
    );
  }

  // =====================================
  //  DELETE REQUEST
  // =====================================

  Future<Map<String, dynamic>> delete(String path) {
    return _execute((client) => client.delete(_uri(path), headers: _headers));
  }
  // =====================================
  // 8. VALIDATE CV FILE
  // =====================================

  static void validateCvFile(PlatformFile file) {
    final name = file.name.toLowerCase();

    if (!name.endsWith('.pdf') && !name.endsWith('.docx')) {
      throw const ApiException('Chỉ hỗ trợ file PDF và DOCX.');
    }

    if (file.size <= 0) {
      throw const ApiException('File CV không có nội dung.');
    }

    if (file.size > maxCvBytes) {
      throw const ApiException(
        'Dung lượng CV không được '
        'vượt quá 5 MB.',
      );
    }
  }

  // =====================================
  // 9. PICK CV FILE
  // =====================================

  static Future<PlatformFile?> pickCv() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,

      allowedExtensions: ['pdf', 'docx'],

      allowMultiple: false,

      // Dùng bytes để hỗ trợ cả Flutter Web.
      withData: true,
    );

    if (result == null || result.files.isEmpty) {
      return null;
    }

    final file = result.files.single;

    validateCvFile(file);

    if (file.bytes == null || file.bytes!.isEmpty) {
      throw const ApiException('Không thể đọc nội dung file CV.');
    }

    return file;
  }

  // =====================================
  // 10. MULTIPART REQUEST
  // =====================================

  Future<Map<String, dynamic>> _multipart(
    String path, {
    required Map<String, String> fields,
    required PlatformFile file,
  }) async {
    validateCvFile(file);

    final bytes = file.bytes;

    if (bytes == null || bytes.isEmpty) {
      throw const ApiException(
        'Không thể đọc file CV. '
        'Vui lòng chọn lại file.',
      );
    }

    if (bytes.length > maxCvBytes) {
      throw const ApiException('Dung lượng CV vượt quá 5 MB.');
    }

    final isPdf = file.name.toLowerCase().endsWith('.pdf');

    final contentType = isPdf
        ? MediaType('application', 'pdf')
        : MediaType(
            'application',
            'vnd.openxmlformats-officedocument'
                '.wordprocessingml.document',
          );

    return _execute((client) async {
      final request = http.MultipartRequest('POST', _uri(path));

      request.headers.addAll(_headers);

      request.fields.addAll(fields);

      request.files.add(
        http.MultipartFile.fromBytes(
          'cv',
          bytes,
          filename: file.name,
          contentType: contentType,
        ),
      );

      final streamedResponse = await client.send(request);

      return http.Response.fromStream(streamedResponse);
    }, timeout: _aiTimeout);
  }

  // =====================================
  // 11. VALIDATE CV SOURCE
  // =====================================

  void _validateCvSource({
    String? cvId,
    PlatformFile? file,
    bool required = true,
  }) {
    final hasSavedCv = cvId != null && cvId.trim().isNotEmpty;

    if (hasSavedCv && file != null) {
      throw const ApiException('Chỉ được chọn một nguồn CV.');
    }

    if (required && !hasSavedCv && file == null) {
      throw const ApiException('Vui lòng chọn CV để tiếp tục.');
    }
  }

  // =====================================
  // 12. CANDIDATE MATCHING
  // =====================================

  Future<Map<String, dynamic>> analyzeCandidateMatching({
    required String jobId,
    String? cvId,
    PlatformFile? file,
    required bool consent,
  }) {
    _validateCvSource(cvId: cvId, file: file);

    if (file != null) {
      return _multipart(
        'matching/candidate',
        fields: {'jobId': jobId, 'consent': consent.toString()},
        file: file,
      );
    }

    return post('matching/candidate', {
      'jobId': jobId,
      'cvId': cvId,
      'consent': consent,
    });
  }

  // =====================================
  // 13. RECRUITER MATCHING
  // =====================================

  Future<Map<String, dynamic>> analyzeRecruiterMatching({
    required String applicationId,
    required bool consent,
  }) {
    return post('matching/recruiter', {
      'applicationId': applicationId,
      'consent': consent,
    });
  }

  // =====================================
  // 14. CANDIDATE MATCHING HISTORY
  // =====================================

  Future<Map<String, dynamic>> getCandidateMatchingHistory({
    required String jobId,
    int page = 1,
    int limit = 20,
  }) {
    return get(
      'matching/candidate/history/'
      '${Uri.encodeComponent(jobId)}',
      query: {'page': page.toString(), 'limit': limit.toString()},
    );
  }

  // =====================================
  // 15. RECRUITER MATCHING HISTORY
  // =====================================

  Future<Map<String, dynamic>> getRecruiterMatchingHistory({
    required String applicationId,
    int page = 1,
    int limit = 20,
  }) {
    return get(
      'matching/recruiter/history/'
      '${Uri.encodeComponent(applicationId)}',
      query: {'page': page.toString(), 'limit': limit.toString()},
    );
  }

  // =====================================
  // 16. MATCHING DETAIL
  // =====================================

  Future<Map<String, dynamic>> getMatchingDetail(String matchingId) {
    return get(
      'matching/detail/'
      '${Uri.encodeComponent(matchingId)}',
    );
  }

  // =====================================
  // 17. START CANDIDATE PRACTICE
  // =====================================

  Future<Map<String, dynamic>> startPractice({
    required String jobId,
    String? cvId,
    PlatformFile? file,
    bool forceNew = false,
    required bool consent,
  }) {
    _validateCvSource(cvId: cvId, file: file, required: false);

    if (file != null) {
      return _multipart(
        'interview/practice/start',
        fields: {
          'jobId': jobId,
          'forceNew': forceNew.toString(),
          'consent': consent.toString(),
        },
        file: file,
      );
    }

    return post('interview/practice/start', {
      'jobId': jobId,

      if (cvId != null && cvId.trim().isNotEmpty) 'cvId': cvId,

      'forceNew': forceNew,

      'consent': consent,
    });
  }

  // =====================================
  // 18. SAVE PRACTICE ANSWERS
  // =====================================

  Future<Map<String, dynamic>> savePracticeAnswers({
    required String interviewId,
    required List<Map<String, dynamic>> answers,
  }) {
    return patch(
      'interview/practice/'
      '${Uri.encodeComponent(interviewId)}'
      '/answers',
      {'answers': answers},
    );
  }

  // =====================================
  // 19. SUBMIT PRACTICE
  // =====================================

  Future<Map<String, dynamic>> submitPractice({
    required String interviewId,
    required List<Map<String, dynamic>> answers,
    required bool consent,
  }) {
    return post(
      'interview/practice/'
      '${Uri.encodeComponent(interviewId)}'
      '/submit',
      {'answers': answers, 'consent': consent},
    );
  }

  // =====================================
  // 20. PRACTICE HISTORY
  // =====================================

  Future<Map<String, dynamic>> getPracticeHistory({
    String? jobId,
    int page = 1,
    int limit = 20,
  }) {
    return get(
      'interview/practice/history',
      query: {
        if (jobId != null && jobId.trim().isNotEmpty) 'jobId': jobId,

        'page': page.toString(),

        'limit': limit.toString(),
      },
    );
  }

  // =====================================
  // 21. RECRUITER PREPARATION
  // =====================================

  Future<Map<String, dynamic>> startPreparation({
    required String applicationId,
    bool forceNew = false,
    required bool consent,
  }) {
    return post('interview/preparation/start', {
      'applicationId': applicationId,
      'forceNew': forceNew,
      'consent': consent,
    });
  }

  // =====================================
  // 22. PREPARATION HISTORY
  // =====================================

  Future<Map<String, dynamic>> getPreparationHistory({
    required String applicationId,
    int page = 1,
    int limit = 20,
  }) {
    return get(
      'interview/preparation/history/'
      '${Uri.encodeComponent(applicationId)}',
      query: {'page': page.toString(), 'limit': limit.toString()},
    );
  }

  // =====================================
  // 23. INTERVIEW DETAIL
  // =====================================

  Future<Map<String, dynamic>> getInterviewDetail(String interviewId) {
    return get(
      'interview/detail/'
      '${Uri.encodeComponent(interviewId)}',
    );
  }
}
