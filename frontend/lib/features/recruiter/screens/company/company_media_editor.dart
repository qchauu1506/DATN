import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../../../core/config/api_config.dart';

/// Bổ sung upload ảnh mà không thay thế
/// form thông tin công ty đang hoạt động.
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
  late Future<Map<String, dynamic>> _future;

  bool _uploading = false;
  String? _error;
  int _version = 0;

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
        json['message'] ?? 'Không tải được ảnh công ty.',
      );
    }

    return Map<String, dynamic>.from(
      json['data'] as Map,
    );
  }

  // ==================================================
  // CHỌN VÀ TẢI ẢNH LÊN SERVER
  // ==================================================

  Future<void> _pickAndUpload(String kind) async {
    if (_uploading) return;

    setState(() {
      _uploading = true;
      _error = null;
    });

    try {
      // Cú pháp file_picker 11.x.
      // Không sử dụng FilePicker.platform nữa.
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
              'Chỉ nhận PNG, JPG, WebP '
              '(logo tối đa 2 MB, ảnh bìa tối đa 5 MB).';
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
              ? result['message'] ?? 'Tải ảnh thất bại.'
              : 'Tải ảnh thất bại.',
        );
      }

      if (!mounted) return;

      setState(() {
        _version++;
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
        });
      }
    }
  }

  // ==================================================
  // HIỂN THỊ ẢNH XEM TRƯỚC
  // ==================================================

  Widget _preview({
    required String url,
    required double height,
    required IconData placeholder,
    required bool available,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Container(
        color: const Color(0xFFEAF2FF),
        height: height,
        width: double.infinity,
        child: available
            ? Image.network(
                '$url?v=$_version',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Icon(
                    placeholder,
                    size: 42,
                    color: const Color(0xFF5884BD),
                  );
                },
              )
            : Icon(
                placeholder,
                size: 42,
                color: const Color(0xFF5884BD),
              ),
      ),
    );
  }

  // ==================================================
  // GIAO DIỆN
  // ==================================================

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: snapshot.hasError
                ? Text(
                    'Không tải được ảnh công ty: '
                    '${snapshot.error}',
                  )
                : const Center(
                    child: CircularProgressIndicator(),
                  ),
          );
        }

        final data = snapshot.data!;

        final id =
            data['companyId']?.toString() ?? '';

        final cover = ApiConfig.uri(
          '/api/company-media/$id/cover',
        ).toString();

        final logo = ApiConfig.uri(
          '/api/company-media/$id/logo',
        ).toString();

        return Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            const Text(
              'Bộ nhận diện doanh nghiệp',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: Color(0xFF203653),
              ),
            ),

            const SizedBox(height: 7),

            const Text(
              'Tải ảnh từ thiết bị. Hình ảnh sẽ xuất '
              'hiện trên trang công ty của ứng viên.',
              style: TextStyle(
                fontSize: 13,
                color: Color(0xFF6A7C96),
              ),
            ),

            const SizedBox(height: 16),

            // Ảnh bìa công ty
            _preview(
              url: cover,
              height: 165,
              placeholder:
                  Icons.photo_size_select_actual_outlined,
              available: data['hasCover'] == true,
            ),

            const SizedBox(height: 10),

            // Logo công ty
            _preview(
              url: logo,
              height: 105,
              placeholder: Icons.apartment_rounded,
              available: data['hasLogo'] == true,
            ),

            const SizedBox(height: 16),

            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                OutlinedButton.icon(
                  onPressed: _uploading
                      ? null
                      : () => _pickAndUpload('cover'),
                  icon: const Icon(
                    Icons.wallpaper_outlined,
                  ),
                  label: const Text('Đổi ảnh bìa'),
                ),

                FilledButton.icon(
                  onPressed: _uploading
                      ? null
                      : () => _pickAndUpload('logo'),
                  icon: const Icon(
                    Icons.add_photo_alternate_outlined,
                  ),
                  label: const Text('Đổi logo'),
                ),
              ],
            ),

            if (_uploading)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: LinearProgressIndicator(),
              ),

            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    color: Colors.red,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}