import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import 'poster_api.dart';

enum PosterDownloadStatus { saved, requested, cancelled }

class PosterDownload {
  PosterDownload._();

  static const _maxImageBytes = 10 * 1024 * 1024;

  // ====================================
  // 1. VALIDATE IMAGE
  // ====================================

  static void _validateImage(PosterImageResult poster) {
    if (poster.bytes.isEmpty) {
      throw Exception('Không có dữ liệu ảnh để tải xuống.');
    }

    if (poster.bytes.lengthInBytes > _maxImageBytes) {
      throw Exception('Dung lượng ảnh vượt quá giới hạn.');
    }

    const signature = [137, 80, 78, 71, 13, 10, 26, 10];

    if (poster.bytes.length < 24) {
      throw Exception('Dữ liệu ảnh không hợp lệ.');
    }

    for (var i = 0; i < signature.length; i++) {
      if (poster.bytes[i] != signature[i]) {
        throw Exception('Ảnh không đúng định dạng PNG.');
      }
    }
  }

  // ====================================
  // 2. NORMALIZE FILE NAME
  // ====================================

  static String _safeFileName(String fileName) {
    var name = fileName.trim();

    name = name.replaceFirst(RegExp(r'\.png$', caseSensitive: false), '');

    name = name
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '-')
        .replaceAll(RegExp(r'-+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');

    if (name.isEmpty) {
      name =
          'salio-recruitment-'
          '${DateTime.now().millisecondsSinceEpoch}';
    }

    if (name.length > 100) {
      name = name.substring(0, 100);
    }

    return '$name.png';
  }

  // ====================================
  // 3. DOWNLOAD / SAVE POSTER
  // ====================================

  static Future<PosterDownloadStatus> save(PosterImageResult poster) async {
    _validateImage(poster);

    final fileName = _safeFileName(poster.fileName);

    final result = await FilePicker.saveFile(
      dialogTitle: 'Lưu ảnh tuyển dụng',
      fileName: fileName,
      type: FileType.custom,
      allowedExtensions: ['png'],
      bytes: poster.bytes,
    );

    // On Web, the browser handles
    // the download. A null path does not
    // necessarily mean cancellation.

    if (kIsWeb) {
      return PosterDownloadStatus.requested;
    }

    // On native platforms, null indicates
    // that no destination was selected.

    if (result == null) {
      return PosterDownloadStatus.cancelled;
    }

    return PosterDownloadStatus.saved;
  }
}
