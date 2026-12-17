import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';
import '../../auth/data/auth_api.dart';
import 'ai_api.dart';

import 'package:http_parser/http_parser.dart';
import '../data/job_cover_api.dart';

// ======================================
// 1. POSTER IMAGE RESULT
// ======================================

class PosterImageResult {
  const PosterImageResult({
    required this.bytes,
    required this.fileName,
    required this.width,
    required this.height,
  });

  final Uint8List bytes;

  final String fileName;

  final int width;

  final int height;

  String get mimeType => 'image/png';

  int get size => bytes.lengthInBytes;
}

// ======================================
// 2. POSTER API
// ======================================

class PosterApi {
  PosterApi(this.token) : _api = AiApi(token);

  final String token;

  final AiApi _api;

  static const _renderTimeout = Duration(seconds: 60);

  static const _maxImageBytes = 10 * 1024 * 1024;

  static const _maxSourceImageBytes = 2 * 1024 * 1024;

  static const languages = ['auto', 'vi', 'en'];

  static const styles = [
    'auto',
    'tech',
    'corporate',
    'hospitality',
    'retail',
    'creative',
  ];
  static const layouts = [
    'auto',
    'full_background',
    'split',
    'curved',
    'editorial',
    'geometric',
    'minimal',
  ];

  static const imagePlacements = ['auto', 'background', 'illustration', 'none'];

  static const ratios = ['1:1', '4:5', '9:16', '16:9'];

  static const dimensions = {
    '1:1': [1080, 1080],
    '4:5': [1080, 1350],
    '9:16': [1080, 1920],
    '16:9': [1920, 1080],
  };

  http.BaseRequest _buildRenderRequest({
    required Uri uri,
    required Map<String, dynamic> payload,
    Uint8List? coverBytes,
  }) {
    if (coverBytes == null) {
      final request = http.Request('POST', uri);

      request.headers.addAll({
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
        'Accept': 'image/png, application/json',
      });

      request.body = jsonEncode(payload);

      return request;
    }

    if (coverBytes.isEmpty || coverBytes.lengthInBytes > _maxSourceImageBytes) {
      throw ApiException('Ảnh quảng bá không hợp lệ hoặc vượt quá 2 MB.');
    }

    final mimeType = JobCoverApi.mimeFor(coverBytes);

    if (mimeType == null) {
      throw ApiException('Chỉ hỗ trợ ảnh JPG, PNG hoặc WebP.');
    }

    final extension = switch (mimeType) {
      'image/jpeg' => 'jpg',
      'image/png' => 'png',
      'image/webp' => 'webp',
      _ => throw ApiException('Định dạng ảnh không được hỗ trợ.'),
    };

    final request = http.MultipartRequest('POST', uri);

    request.headers.addAll({
      'Authorization': 'Bearer $token',
      'Accept': 'image/png, application/json',
    });

    request.fields['payload'] = jsonEncode(payload);

    request.files.add(
      http.MultipartFile.fromBytes(
        'image',
        coverBytes,
        filename: 'cover.$extension',
        contentType: MediaType.parse(mimeType),
      ),
    );

    return request;
  }

  // ====================================
  // 3. VALIDATE OPTIONS
  // ====================================

  void _validateOptions({
    required String language,
    required String style,
    required String ratio,
  }) {
    if (!languages.contains(language)) {
      throw const ApiException('Ngôn ngữ poster không hợp lệ.');
    }

    if (!styles.contains(style)) {
      throw const ApiException('Phong cách poster không hợp lệ.');
    }

    if (!ratios.contains(ratio)) {
      throw const ApiException('Tỷ lệ ảnh không hợp lệ.');
    }
  }

  // ====================================
  // 4. VALIDATE JOB DRAFT
  // ====================================

  void _validateJob(Map<String, dynamic> job) {
    final title = job['title']?.toString().trim() ?? '';

    if (title.isEmpty) {
      throw const ApiException(
        'Vui lòng nhập vị trí tuyển dụng '
        'trước khi tạo ảnh.',
      );
    }

    if (title.length > 200) {
      throw const ApiException(
        'Tên vị trí tuyển dụng không được '
        'vượt quá 200 ký tự.',
      );
    }

    final salaryMin = job['salaryMin'];

    final salaryMax = job['salaryMax'];

    if (salaryMin is num && salaryMax is num && salaryMax < salaryMin) {
      throw const ApiException(
        'Mức lương tối đa không được nhỏ hơn '
        'mức lương tối thiểu.',
      );
    }
  }

  // ====================================
  // 5. BUILD JOB PAYLOAD
  // ====================================

  Map<String, dynamic> _buildJobPayload(Map<String, dynamic> job) {
    _validateJob(job);

    final employmentType = job['employmentType'];

    final workplaceType = job['workplaceType'];

    final experienceLevel = job['experienceLevel'];

    return {
      'title': job['title'].toString().trim(),

      'description': job['description']?.toString().trim() ?? '',

      'requirements': job['requirements']?.toString().trim() ?? '',

      'benefits': job['benefits']?.toString().trim() ?? '',

      'location': job['location']?.toString().trim() ?? '',

      if (job['salaryMin'] is num) 'salaryMin': job['salaryMin'],

      if (job['salaryMax'] is num) 'salaryMax': job['salaryMax'],

      'salaryNegotiable': job['salaryNegotiable'] == true,

      if (job['hiringCount'] is int) 'hiringCount': job['hiringCount'],

      if (employmentType is String && employmentType.isNotEmpty)
        'employmentType': employmentType,

      if (workplaceType is String && workplaceType.isNotEmpty)
        'workplaceType': workplaceType,

      if (experienceLevel is String && experienceLevel.isNotEmpty)
        'experienceLevel': experienceLevel,
    };
  }

  // ====================================
  // 6. GENERATE POSTER CONTENT
  // ====================================

  Future<Map<String, dynamic>> generateContent({
    required Map<String, dynamic> job,
    String language = 'vi',
    String style = 'auto',
    String ratio = '4:5',
  }) async {
    _validateOptions(language: language, style: style, ratio: ratio);

    final response = await _api.post('poster/generate', {
      'job': _buildJobPayload(job),

      'language': language,

      'style': style,

      'ratio': ratio,
    });

    final data = response['data'];

    if (data is! Map<String, dynamic>) {
      throw const ApiException('Nội dung poster trả về không hợp lệ.');
    }

    if (data['content'] is! Map<String, dynamic> ||
        data['design'] is! Map<String, dynamic>) {
      throw const ApiException('Không thể đọc nội dung thiết kế.');
    }

    return data;
  }

  // ====================================
  // 7. READ ERROR RESPONSE
  // ====================================

  String _readError(int statusCode, Uint8List bytes) {
    try {
      final decoded = jsonDecode(utf8.decode(bytes));

      if (decoded is Map<String, dynamic>) {
        final message = decoded['message'];

        if (message is String && message.trim().isNotEmpty) {
          return message;
        }
      }
    } catch (_) {
      // Response may not contain JSON.
    }

    switch (statusCode) {
      case 400:
        return 'Thông tin poster không hợp lệ.';

      case 401:
        return 'Phiên đăng nhập đã hết hạn. '
            'Vui lòng đăng nhập lại.';

      case 403:
        return 'Bạn không có quyền '
            'sử dụng chức năng này.';

      case 404:
        return 'Không tìm thấy thông tin '
            'doanh nghiệp.';

      case 413:
        return 'Ảnh hoặc nội dung vượt quá dung lượng cho phép.';

      case 415:
        return 'Định dạng dữ liệu '
            'không được hỗ trợ.';

      case 422:
        return 'Nội dung quá dài so với '
            'bố cục ảnh. Vui lòng rút gọn.';

      case 429:
        return 'Bạn đã gửi quá nhiều yêu cầu. '
            'Vui lòng thử lại sau.';

      case 503:
        return 'Dịch vụ tạo ảnh '
            'tạm thời chưa sẵn sàng.';

      case 504:
        return 'Quá thời gian xử lý ảnh.';

      default:
        return 'Không thể tạo ảnh tuyển dụng. '
            'Vui lòng thử lại.';
    }
  }

  // ====================================
  // 8. READ RESPONSE WITH SIZE LIMIT
  // ====================================

  Future<Uint8List> _readBytes(http.StreamedResponse response) async {
    final contentLength = response.contentLength;

    if (contentLength != null && contentLength > _maxImageBytes) {
      throw const ApiException('Dung lượng ảnh vượt quá giới hạn.');
    }

    final builder = BytesBuilder(copy: false);

    await for (final chunk in response.stream) {
      if (builder.length + chunk.length > _maxImageBytes) {
        throw const ApiException('Dung lượng ảnh vượt quá giới hạn.');
      }

      builder.add(chunk);
    }

    return builder.takeBytes();
  }

  // ====================================
  // 9. VALIDATE PNG
  // ====================================

  bool _isPng(Uint8List bytes) {
    const signature = [137, 80, 78, 71, 13, 10, 26, 10];

    if (bytes.length < 24) {
      return false;
    }

    for (var i = 0; i < signature.length; i++) {
      if (bytes[i] != signature[i]) {
        return false;
      }
    }

    return true;
  }

  // ====================================
  // 10. SAFE FILE NAME
  // ====================================

  String _readFileName(String? disposition) {
    if (disposition != null) {
      final match = RegExp(
        r'filename="([a-zA-Z0-9_-]+\.png)"',
        caseSensitive: false,
      ).firstMatch(disposition);

      final name = match?.group(1);

      if (name != null && name.isNotEmpty) {
        return name;
      }
    }

    return 'salio-recruitment-'
        '${DateTime.now().millisecondsSinceEpoch}'
        '.png';
  }

  // ====================================
  // 11. RENDER POSTER
  // ====================================

  Future<PosterImageResult> renderPoster({
    required Map<String, dynamic> job,
    required Map<String, dynamic> content,
    required Map<String, dynamic> design,
    Uint8List? coverBytes,
  }) async {
    final language = content['language']?.toString() ?? '';

    final style = design['style']?.toString() ?? '';

    final ratio = design['ratio']?.toString() ?? '';

    _validateOptions(language: language, style: style, ratio: ratio);

    if (language == 'auto' || style == 'auto') {
      throw const ApiException(
        'Vui lòng tạo nội dung poster '
        'trước khi xuất ảnh.',
      );
    }

    final layout = design['layout'] ?? 'auto';
    final placement = design['imagePlacement'] ?? 'auto';
    final useImageColors = design['useImageColors'] ?? true;
    if (!layouts.contains(layout) ||
        !imagePlacements.contains(placement) ||
        useImageColors is! bool) {
      throw const ApiException('Tùy chọn thiết kế không hợp lệ.');
    }
    final image = placement == 'none' ? null : coverBytes;
    final jobPayload = _buildJobPayload(job);

    final client = http.Client();

    try {
      Future<PosterImageResult> execute() async {
        final request = _buildRenderRequest(
          uri: ApiConfig.uri('/api/ai/poster/render'),
          payload: {
            'job': jobPayload,
            'content': {...content, 'style': style},
            'design': {
              ...design,
              'layout': layout,
              'imagePlacement': image == null ? 'none' : placement,
              'useImageColors': image != null && useImageColors,
            },
          },
          coverBytes: image,
        );

        final response = await client.send(request);

        final bytes = await _readBytes(response);

        if (response.statusCode != 200) {
          throw ApiException(_readError(response.statusCode, bytes));
        }

        final contentType = response.headers['content-type']
            ?.toLowerCase()
            .split(';')
            .first
            .trim();

        if (contentType != 'image/png' || !_isPng(bytes)) {
          throw const ApiException(
            'Máy chủ không trả về '
            'ảnh PNG hợp lệ.',
          );
        }

        // Read actual PNG dimensions
        // from the IHDR chunk.

        final header = ByteData.sublistView(bytes);

        final width = header.getUint32(16, Endian.big);

        final height = header.getUint32(20, Endian.big);

        final expected = dimensions[ratio]!;

        if (width != expected[0] || height != expected[1]) {
          throw const ApiException(
            'Kích thước ảnh trả về '
            'không đúng với thiết kế.',
          );
        }

        return PosterImageResult(
          bytes: bytes,

          fileName: _readFileName(response.headers['content-disposition']),

          width: width,

          height: height,
        );
      }

      return await execute().timeout(_renderTimeout);
    } on TimeoutException {
      throw const ApiException(
        'Quá thời gian tạo ảnh. '
        'Vui lòng thử lại.',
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
}
