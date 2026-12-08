import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../../../core/config/api_config.dart';

/// Quản lý logo và ảnh bìa của doanh nghiệp.
/// Không thay thế form thông tin công ty hiện tại.
class CompanyMediaEditor extends StatefulWidget {
  final String accessToken;

  const CompanyMediaEditor({
    super.key,
    required this.accessToken,
  });

  @override
  State<CompanyMediaEditor> createState() =>
      _CompanyMediaEditorState();
}

class _CompanyMediaEditorState
    extends State<CompanyMediaEditor> {
  static const _navy = Color(0xFF203653);
  static const _blue = Color(0xFF548BD0);
  static const _muted = Color(0xFF6A7C96);
  static const _border = Color(0xFFE2EAF5);
  static const _lightBlue = Color(0xFFEAF2FF);

  late Future<Map<String, dynamic>> _future;

  bool _uploading = false;

  String? _uploadingKind;
  String? _error;

  int _version = DateTime.now().millisecondsSinceEpoch;

  @override
  void initState() {
    super.initState();
    _future = _getMine();
  }

  // ==================================================
  // LẤY THÔNG TIN HÌNH ẢNH CÔNG TY
  // ==================================================

  Future<Map<String, dynamic>> _getMine() async {
    final response = await http.get(
      ApiConfig.uri('/api/company-media/me'),
      headers: {
        'Authorization': 'Bearer ${widget.accessToken}',
        'Accept': 'application/json',
      },
    ).timeout(const Duration(seconds: 25));

    final json = jsonDecode(
      utf8.decode(response.bodyBytes),
    );

    if (json is! Map) {
      throw Exception('Phản hồi API không hợp lệ.');
    }

    if (response.statusCode != 200 ||
        json['success'] == false) {
      throw Exception(
        json['message'] ??
            'Không tải được ảnh công ty.',
      );
    }

    return Map<String, dynamic>.from(
      json['data'] as Map,
    );
  }

  // ==================================================
  // TẠO URL ẢNH
  // ==================================================

  String _mediaUrl(
    String companyId,
    String kind,
  ) {
    return ApiConfig.uri(
      '/api/company-media/$companyId/$kind',
    ).replace(
      queryParameters: {
        'v': '$_version',
      },
    ).toString();
  }

  // ==================================================
  // TẢI LẠI HÌNH ẢNH
  // ==================================================

  void _reload() {
    if (_uploading) return;

    setState(() {
      _error = null;
      _version =
          DateTime.now().millisecondsSinceEpoch;
      _future = _getMine();
    });
  }

  // ==================================================
  // CHỌN ẢNH VÀ TẢI LÊN BACKEND
  // ==================================================

  Future<void> _pickAndUpload(String kind) async {
    if (_uploading) return;

    setState(() {
      _uploading = true;
      _uploadingKind = kind;
      _error = null;
    });

    try {
      final selected = await FilePicker.pickFiles(
        type: FileType.image,
        withData: true,
        allowMultiple: false,
      );

      if (!mounted) return;

      if (selected == null ||
          selected.files.isEmpty) {
        return;
      }

      final file = selected.files.single;
      final bytes = file.bytes;

      final ext = file.extension?.toLowerCase();

      final mime = switch (ext) {
        'jpg' || 'jpeg' => 'image/jpeg',
        'png' => 'image/png',
        'webp' => 'image/webp',
        _ => '',
      };

      final limit = kind == 'logo'
          ? 2 * 1024 * 1024
          : 5 * 1024 * 1024;

      if (bytes == null ||
          bytes.isEmpty ||
          bytes.length > limit ||
          mime.isEmpty) {
        setState(() {
          _error =
              'Chỉ nhận ảnh PNG, JPG hoặc WebP. '
              'Logo tối đa 2 MB, '
              'ảnh bìa tối đa 5 MB.';
        });

        return;
      }

      final response = await http.put(
        ApiConfig.uri('/api/company-media/$kind'),
        headers: {
          'Authorization':
              'Bearer ${widget.accessToken}',
          'Content-Type': mime,
          'Accept': 'application/json',
        },
        body: bytes,
      ).timeout(const Duration(seconds: 40));

      final result = jsonDecode(
        utf8.decode(response.bodyBytes),
      );

      if (result is! Map ||
          response.statusCode != 200 ||
          result['success'] == false) {
        throw Exception(
          result is Map
              ? result['message'] ??
                  'Tải ảnh thất bại.'
              : 'Tải ảnh thất bại.',
        );
      }

      if (!mounted) return;

      setState(() {
        _version =
            DateTime.now().millisecondsSinceEpoch;

        _future = _getMine();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF298A72),
          content: Text(
            kind == 'logo'
                ? 'Đã cập nhật logo công ty.'
                : 'Đã cập nhật ảnh bìa.',
          ),
        ),
      );
    } on TimeoutException {
      if (!mounted) return;

      setState(() {
        _error =
            'Kết nối quá thời gian. Vui lòng thử lại.';
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _error = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _uploading = false;
          _uploadingKind = null;
        });
      }
    }
  }

  // ==================================================
  // HÌNH ẢNH MẶC ĐỊNH
  // ==================================================

  Widget _placeholder({
    required IconData icon,
    required double size,
  }) {
    return Center(
      child: Icon(
        icon,
        color: const Color(0xFF83A7D5),
        size: size,
      ),
    );
  }

  // ==================================================
  // HIỂN THỊ ẢNH TỰ CĂN CHỈNH
  // ==================================================

  Widget _networkImage({
    required String url,
    required BoxFit fit,
    required IconData placeholder,
    double iconSize = 40,
  }) {
    if (url.trim().isEmpty) {
      return _placeholder(
        icon: placeholder,
        size: iconSize,
      );
    }

    return Image.network(
      url,

      width: double.infinity,
      height: double.infinity,

      // Giữ nguyên tỷ lệ ảnh.
      fit: fit,

      // Luôn căn giữa hình ảnh.
      alignment: Alignment.center,

      filterQuality: FilterQuality.medium,

      loadingBuilder: (
        context,
        child,
        loadingProgress,
      ) {
        if (loadingProgress == null) {
          return child;
        }

        final total =
            loadingProgress.expectedTotalBytes;

        return Center(
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            color: _blue,
            value: total != null && total > 0
                ? loadingProgress
                        .cumulativeBytesLoaded /
                    total
                : null,
          ),
        );
      },

      errorBuilder: (
        context,
        error,
        stackTrace,
      ) {
        return _placeholder(
          icon: placeholder,
          size: iconSize,
        );
      },
    );
  }

  // ==================================================
  // NÚT TẢI ẢNH
  // ==================================================

  Widget _uploadButton({
    required String kind,
    required String label,
    required IconData icon,
  }) {
    final isCurrent =
        _uploading && _uploadingKind == kind;

    return OutlinedButton.icon(
      onPressed: _uploading
          ? null
          : () => _pickAndUpload(kind),

      icon: isCurrent
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
              ),
            )
          : Icon(icon, size: 19),

      label: Text(
        isCurrent ? 'Đang tải ảnh...' : label,
      ),

      style: OutlinedButton.styleFrom(
        foregroundColor: _blue,
        padding: const EdgeInsets.symmetric(
          horizontal: 17,
          vertical: 13,
        ),
        side: const BorderSide(
          color: Color(0xFFBED3EF),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  // ==================================================
  // ẢNH BÌA
  // ==================================================

  Widget _coverSection({
    required String url,
    required bool available,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Ảnh bìa công ty',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: _navy,
          ),
        ),

        const SizedBox(height: 10),

        ClipRRect(
          borderRadius: BorderRadius.circular(18),

          child: AspectRatio(
            // Tự căn kích thước theo chiều rộng.
            aspectRatio: 16 / 6,

            child: Container(
              color: _lightBlue,

              child: available
                  ? _networkImage(
                      url: url,

                      // Phủ kín toàn bộ ảnh bìa.
                      fit: BoxFit.cover,

                      placeholder:
                          Icons.landscape_outlined,

                      iconSize: 46,
                    )
                  : _placeholder(
                      icon: Icons.landscape_outlined,
                      size: 46,
                    ),
            ),
          ),
        ),

        const SizedBox(height: 12),

        Wrap(
          spacing: 12,
          runSpacing: 10,
          crossAxisAlignment:
              WrapCrossAlignment.center,

          children: [
            _uploadButton(
              kind: 'cover',
              label: available
                  ? 'Đổi ảnh bìa'
                  : 'Tải ảnh bìa',
              icon: Icons.wallpaper_outlined,
            ),

            const Text(
              'Khuyến nghị: 1600 × 600 px\n'
              'JPG, PNG, WebP · Tối đa 5 MB',
              style: TextStyle(
                color: _muted,
                fontSize: 11,
                height: 1.5,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ==================================================
  // LOGO CÔNG TY
  // ==================================================

  Widget _logoSection({
    required String url,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Logo công ty',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: _navy,
          ),
        ),

        const SizedBox(height: 12),

        Row(
          crossAxisAlignment:
              CrossAxisAlignment.center,

          children: [
            // Logo luôn có khung vuông.
            Container(
              width: 108,
              height: 108,

              clipBehavior: Clip.antiAlias,

              decoration: BoxDecoration(
                color: Colors.white,

                borderRadius:
                    BorderRadius.circular(20),

                border: Border.all(
                  color: _border,
                ),
              ),

              child: Padding(
                padding: const EdgeInsets.all(10),

                child: _networkImage(
                  url: url,

                  // Hiển thị đầy đủ logo.
                  fit: BoxFit.contain,

                  placeholder:
                      Icons.apartment_rounded,

                  iconSize: 42,
                ),
              ),
            ),

            const SizedBox(width: 16),

            Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,

                children: [
                  _uploadButton(
                    kind: 'logo',
                    label: url.isNotEmpty
                        ? 'Đổi logo'
                        : 'Tải logo',

                    icon:
                        Icons.add_photo_alternate_outlined,
                  ),

                  const SizedBox(height: 9),

                  const Text(
                    'Khuyến nghị: 400 × 400 px',
                    style: TextStyle(
                      color: _muted,
                      fontSize: 11,
                    ),
                  ),

                  const SizedBox(height: 4),

                  const Text(
                    'JPG, PNG, WebP · Tối đa 2 MB',
                    style: TextStyle(
                      color: _muted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ==================================================
  // TIÊU ĐỀ
  // ==================================================

  Widget _header() {
    return Row(
      crossAxisAlignment:
          CrossAxisAlignment.start,

      children: [
        Container(
          width: 47,
          height: 47,

          decoration: BoxDecoration(
            color: _lightBlue,
            borderRadius:
                BorderRadius.circular(14),
          ),

          child: const Icon(
            Icons.photo_library_outlined,
            color: _blue,
            size: 25,
          ),
        ),

        const SizedBox(width: 12),

        const Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [
              Text(
                'Bộ nhận diện doanh nghiệp',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: _navy,
                ),
              ),

              SizedBox(height: 5),

              Text(
                'Hình ảnh giúp ứng viên nhận diện '
                'và hiểu rõ hơn về doanh nghiệp.',
                style: TextStyle(
                  fontSize: 12,
                  color: _muted,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ==================================================
  // THÔNG BÁO LỖI
  // ==================================================

  Widget _errorMessage(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(
        color: const Color(0xFFFFEEEE),
        borderRadius: BorderRadius.circular(12),
      ),

      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          const Icon(
            Icons.error_outline,
            color: Color(0xFFBC5964),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: Color(0xFFBC5964),
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==================================================
  // GIAO DIỆN CHÍNH
  // ==================================================

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,

      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          if (snapshot.hasError) {
            return Column(
              children: [
                _errorMessage(
                  'Không tải được ảnh công ty: '
                  '${snapshot.error}',
                ),

                const SizedBox(height: 12),

                OutlinedButton.icon(
                  onPressed: _reload,
                  icon: const Icon(
                    Icons.refresh_rounded,
                  ),
                  label: const Text('Thử lại'),
                ),
              ],
            );
          }

          return const Padding(
            padding: EdgeInsets.all(25),
            child: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        final data = snapshot.data!;

        final id =
            data['companyId']?.toString() ?? '';

        final coverUrl = _mediaUrl(
          id,
          'cover',
        );

        final logoUrl = data['hasLogo'] == true
            ? _mediaUrl(id, 'logo')
            : data['logoUrl']?.toString() ?? '';

        return Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,

          children: [
            _header(),

            const SizedBox(height: 24),

            _coverSection(
              url: coverUrl,
              available: data['hasCover'] == true,
            ),

            const SizedBox(height: 24),

            const Divider(
              color: _border,
            ),

            const SizedBox(height: 20),

            _logoSection(
              url: logoUrl,
            ),

            if (_uploading) ...[
              const SizedBox(height: 18),

              const LinearProgressIndicator(
                color: _blue,
                backgroundColor: _lightBlue,
              ),
            ],

            if (_error != null) ...[
              const SizedBox(height: 14),

              _errorMessage(_error!),
            ],
          ],
        );
      },
    );
  }
}