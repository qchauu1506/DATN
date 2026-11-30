import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../../../core/config/api_config.dart';

/// Ảnh ứng viên: gọi Backend bằng Bearer Token, KHÔNG đưa token vào URL.
/// Ưu tiên applicationId: route kiểm tra ứng viên đã nộp vào tin của recruiter.
class RecruiterCandidateAvatar extends StatefulWidget {
  final String accessToken;
  final String? candidateId;
  final String? applicationId;
  final double radius;

  const RecruiterCandidateAvatar({
    super.key,
    required this.accessToken,
    this.candidateId,
    this.applicationId,
    this.radius = 22,
  });

  @override
  State<RecruiterCandidateAvatar> createState() =>
      _RecruiterCandidateAvatarState();
}

class _AvatarResult {
  final Uint8List? bytes;
  final String? error;

  const _AvatarResult({this.bytes, this.error});
}

class _RecruiterCandidateAvatarState extends State<RecruiterCandidateAvatar> {
  late Future<_AvatarResult> _image;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant RecruiterCandidateAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.candidateId != widget.candidateId ||
        oldWidget.applicationId != widget.applicationId ||
        oldWidget.accessToken != widget.accessToken) {
      _load();
    }
  }

  void _load() => _image = _readAvatar();

  Future<_AvatarResult> _readAvatar() async {
    final applicationId = widget.applicationId?.trim() ?? '';
    final candidateId = widget.candidateId?.trim() ?? '';
    if (applicationId.isEmpty && candidateId.isEmpty) {
      return const _AvatarResult(error: 'Thiếu ID đơn ứng tuyển/ứng viên.');
    }
    final path = applicationId.isNotEmpty
        ? '/api/recruiter/candidate-avatars/application/${Uri.encodeComponent(applicationId)}'
        : '/api/recruiter/candidate-avatars/${Uri.encodeComponent(candidateId)}';

    try {
      final response = await http.get(
        ApiConfig.uri(path),
        headers: {
          'Authorization': 'Bearer ${widget.accessToken}',
          'Accept': 'image/png,image/jpeg,image/webp,application/json',
        },
      ).timeout(const Duration(seconds: 15));

      final type = (response.headers['content-type'] ?? '').toLowerCase();
      if (response.statusCode == 200) {
        if (type.startsWith('image/') && response.bodyBytes.isNotEmpty) {
          return _AvatarResult(bytes: response.bodyBytes);
        }
        return const _AvatarResult(error: 'API trả 200 nhưng không phải ảnh.');
      }

      String message = 'Lỗi HTTP ${response.statusCode} khi tải ảnh.';
      try {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is Map && decoded['message'] != null) {
          message = decoded['message'].toString();
        }
      } catch (_) {
        // Giữ nguyên mã HTTP khi phản hồi không phải JSON.
      }

      // Ứng viên chưa có ảnh là trường hợp bình thường.
      if (response.statusCode == 404 &&
          (message.toLowerCase().contains('chưa có ảnh') ||
           message.toLowerCase().contains('chưa đặt ảnh'))) {
        return const _AvatarResult();
      }
      return _AvatarResult(error: 'HTTP ${response.statusCode}: $message');
    } on TimeoutException {
      return const _AvatarResult(error: 'Tải avatar quá thời gian (15 giây).');
    } on http.ClientException {
      return const _AvatarResult(error: 'Không kết nối được API avatar.');
    } catch (error) {
      return _AvatarResult(error: 'Lỗi avatar: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final diameter = widget.radius * 2;
    return FutureBuilder<_AvatarResult>(
      future: _image,
      builder: (context, snapshot) {
        final result = snapshot.data;
        final bytes = result?.bytes;
        final error = result?.error;
        final image = CircleAvatar(
          radius: widget.radius,
          backgroundColor: const Color(0xFFEDF5FF),
          child: ClipOval(
            child: bytes != null && bytes.isNotEmpty
                ? Image.memory(
                    bytes,
                    width: diameter,
                    height: diameter,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    errorBuilder: (_, __, ___) => Icon(
                      Icons.broken_image_outlined,
                      size: widget.radius,
                      color: const Color(0xFFBF6774),
                    ),
                  )
                : Icon(
                    error == null
                        ? Icons.person_outline_rounded
                        : Icons.warning_amber_rounded,
                    color: error == null
                        ? const Color(0xFF4588DC)
                        : const Color(0xFFBA5362),
                    size: widget.radius,
                  ),
          ),
        );
        if (error == null) return image;
        return Tooltip(
          message: error,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () {
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                SnackBar(content: Text('Avatar ứng viên: $error')),
              );
            },
            child: image,
          ),
        );
      },
    );
  }
}
