
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../theme/app_theme.dart';

class AccountAvatar extends StatefulWidget {
  final String accessToken;
  final String fullName;
  final double radius;
  final bool editable;

  const AccountAvatar({
    super.key,
    required this.accessToken,
    required this.fullName,
    this.radius = 34,
    this.editable = true,
  });

  @override
  State<AccountAvatar> createState() => _AccountAvatarState();
}

class _AccountAvatarState extends State<AccountAvatar> {
  static const _timeout = Duration(seconds: 25);
  static const _maxSize = 2 * 1024 * 1024;

  Uint8List? _imageBytes;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadAvatar();
  }

  void _notify(String message, {bool error = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error
            ? const Color(0xFFB95668)
            : const Color(0xFF278B72),
      ),
    );
  }

  Map<String, String> get _headers => {
        'Authorization': 'Bearer ${widget.accessToken}',
        'Accept': 'application/json',
      };

  Future<void> _loadAvatar() async {
    try {
      final response = await http.get(
        ApiConfig.uri('/api/account/avatar'),
        headers: _headers,
      ).timeout(_timeout);

      if (!mounted) return;

      if (response.statusCode == 200) {
        setState(() {
          _imageBytes = response.bodyBytes;
        });
      } else if (response.statusCode == 404) {
        setState(() {
          _imageBytes = null;
        });
      } else {
        _notify(
          'Không tải được avatar '
          '(HTTP ${response.statusCode}).',
          error: true,
        );
      }
    } catch (_) {
      // Giữ avatar mặc định khi không kết nối được.
    }
  }

  String _errorMessage(http.Response response) {
    try {
      final decoded = jsonDecode(
        utf8.decode(response.bodyBytes),
      );

      if (decoded is Map &&
          decoded['message'] != null) {
        return decoded['message'].toString();
      }
    } catch (_) {}

    return 'Thao tác thất bại '
        '(HTTP ${response.statusCode}).';
  }

  Future<void> _chooseImage() async {
    if (_busy) return;

    try {
      
final result = await FilePicker.pickFiles(
  type: FileType.custom,
  allowedExtensions: const [
    'jpg',
    'jpeg',
    'png',
    'webp',
  ],
  allowMultiple: false,
  withData: true,
);


      if (result == null || result.files.isEmpty) {
        return;
      }

      final file = result.files.single;
      final bytes = file.bytes;

      if (bytes == null || bytes.isEmpty) {
        _notify(
          'Không đọc được ảnh đã chọn.',
          error: true,
        );
        return;
      }

      if (bytes.length > _maxSize) {
        _notify(
          'Vui lòng chọn ảnh không quá 2 MB.',
          error: true,
        );
        return;
      }

      if (!mounted) return;

      setState(() => _busy = true);

      final response = await http.put(
        ApiConfig.uri('/api/account/avatar'),
        headers: {
          ..._headers,
          'Content-Type': 'application/octet-stream',
        },
        body: bytes,
      ).timeout(_timeout);

      if (response.statusCode < 200 ||
          response.statusCode >= 300) {
        throw Exception(_errorMessage(response));
      }

      await _loadAvatar();
      _notify('Cập nhật ảnh đại diện thành công!');
    } on TimeoutException {
      _notify(
        'Tải ảnh lên quá thời gian.',
        error: true,
      );
    } catch (error) {
      _notify(
        'Không thể cập nhật avatar: $error',
        error: true,
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _deleteAvatar() async {
    if (_busy) return;

    setState(() => _busy = true);

    try {
      final response = await http.delete(
        ApiConfig.uri('/api/account/avatar'),
        headers: _headers,
      ).timeout(_timeout);

      if (response.statusCode < 200 ||
          response.statusCode >= 300) {
        throw Exception(_errorMessage(response));
      }

      if (!mounted) return;

      setState(() => _imageBytes = null);

      _notify('Đã xóa ảnh đại diện.');
    } catch (error) {
      _notify(
        'Không thể xóa avatar: $error',
        error: true,
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _showOptions() async {
    if (!widget.editable || _busy) return;

    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            16, 0, 16, 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ListTile(
                title: Text(
                  'Ảnh đại diện',
                  style: TextStyle(
                    color: AppColors.navy,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                subtitle: Text(
                  'JPG, PNG hoặc WebP – tối đa 2 MB.',
                ),
              ),
              ListTile(
                leading: const Icon(
                  Icons.add_photo_alternate_outlined,
                  color: AppColors.blue,
                ),
                title: const Text('Chọn ảnh mới'),
                onTap: () {
                  Navigator.pop(sheetContext, 'upload');
                },
              ),
              if (_imageBytes != null)
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline,
                    color: Colors.red,
                  ),
                  title: const Text('Xóa avatar'),
                  onTap: () {
                    Navigator.pop(sheetContext, 'delete');
                  },
                ),
            ],
          ),
        ),
      ),
    );

    if (!mounted) return;

    if (action == 'upload') {
      await _chooseImage();
    } else if (action == 'delete') {
      await _deleteAvatar();
    }
  }

  String get _initials {
    final words = widget.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .toList();

    if (words.isEmpty) return 'S';

    if (words.length == 1) {
      return words.first[0].toUpperCase();
    }

    return (
      words.first[0] + words.last[0]
    ).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final diameter = widget.radius * 2;

    return Tooltip(
      message: widget.editable
          ? 'Cập nhật avatar'
          : widget.fullName,
      child: InkWell(
        onTap: widget.editable ? _showOptions : null,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: diameter + 4,
          height: diameter + 4,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: ClipOval(
                  child: _imageBytes == null
                      ? Container(
                          color: const Color(0xFFDCEBFF),
                          alignment: Alignment.center,
                          child: Text(
                            _initials,
                            style: TextStyle(
                              fontSize:
                                  widget.radius * 0.68,
                              color: AppColors.blueDark,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        )
                      : Image.memory(
                          _imageBytes!,
                          fit: BoxFit.cover,
                          gaplessPlayback: true,
                        ),
                ),
              ),

              if (widget.editable && !_busy)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: EdgeInsets.all(
                      widget.radius >= 30 ? 5 : 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.blue,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white,
                        width: 2,
                      ),
                    ),
                    child: Icon(
                      Icons.camera_alt_rounded,
                      size: widget.radius >= 30 ? 13 : 10,
                      color: Colors.white,
                    ),
                  ),
                ),

              if (_busy)
                Positioned.fill(
                  child: Container(
                    decoration: const BoxDecoration(
                      color: Color(0x88000000),
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
