import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../data/admin_user_api.dart';

/// Avatar cá nhân trong khu vực Admin.
/// 404: chưa tải avatar -> biểu tượng thay thế.
/// 401/403/500 hoặc phản hồi không phải ảnh -> biểu tượng cảnh báo,
/// nhấn vào để thử tải lại (không âm thầm che lỗi kết nối).
class AdminUserAvatar extends StatefulWidget {
  final String accessToken;
  final String userId;
  final String role;
  final double radius;

  const AdminUserAvatar({
    super.key,
    required this.accessToken,
    required this.userId,
    required this.role,
    this.radius = 24,
  });

  @override
  State<AdminUserAvatar> createState() => _AdminUserAvatarState();
}

class _AdminUserAvatarState extends State<AdminUserAvatar> {
  late Future<Uint8List?> _future;

  @override
  void initState() {
    super.initState();
    _requestAvatar();
  }

  @override
  void didUpdateWidget(covariant AdminUserAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId ||
        oldWidget.accessToken != widget.accessToken) {
      _requestAvatar();
    }
  }

  void _requestAvatar() {
    _future = AdminUserApi(widget.accessToken).getAvatar(widget.userId);
  }

  void _retry() {
    setState(_requestAvatar);
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.role == 'recruiter'
        ? const Color(0xFF367FC5)
        : const Color(0xFF7566C6);
    final fallbackIcon = widget.role == 'recruiter'
        ? Icons.business_center_outlined
        : Icons.person_outline_rounded;

    return FutureBuilder<Uint8List?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Tooltip(
            message: 'Lỗi tải avatar: ${snapshot.error}. Nhấn để thử lại.',
            child: InkWell(
              onTap: _retry,
              customBorder: const CircleBorder(),
              child: CircleAvatar(
                radius: widget.radius,
                backgroundColor: const Color(0xFFFFF1DF),
                child: Icon(
                  Icons.broken_image_outlined,
                  color: const Color(0xFFB76B2C),
                  size: widget.radius,
                ),
              ),
            ),
          );
        }

        final bytes = snapshot.data;
        final hasImage = bytes != null && bytes.isNotEmpty;
        return CircleAvatar(
          radius: widget.radius,
          backgroundColor: const Color(0xFFF0EDFF),
          child: ClipOval(
            child: hasImage
                ? Image.memory(
                    bytes,
                    width: widget.radius * 2,
                    height: widget.radius * 2,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    errorBuilder: (context, error, stackTrace) => Tooltip(
                      message: 'Không giải mã được ảnh đại diện từ Backend.',
                      child: Icon(
                        Icons.broken_image_outlined,
                        color: const Color(0xFFB76B2C),
                        size: widget.radius,
                      ),
                    ),
                  )
                : Icon(
                    fallbackIcon,
                    color: accent,
                    size: widget.radius,
                  ),
          ),
        );
      },
    );
  }
}
