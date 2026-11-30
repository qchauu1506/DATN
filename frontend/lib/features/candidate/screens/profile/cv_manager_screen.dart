import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

import '../../../../core/theme/app_theme.dart';
import '../../data/cv_api.dart';
import '../../data/cv_model.dart';
import 'cv_preview_screen.dart';

class CvManagerScreen extends StatefulWidget {
  final String accessToken;

  const CvManagerScreen({super.key, required this.accessToken});

  @override
  State<CvManagerScreen> createState() => _CvManagerScreenState();
}

class _CvManagerScreenState extends State<CvManagerScreen> {
  final CvApi _api = CvApi();

  List<CvModel> _cvs = [];

  bool _loading = true;
  bool _working = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  

Future<void> _preview(CvModel cv) async {
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => CvPreviewScreen(
        title: cv.title,
        pdfFuture: _api.getCvPdf(
          token: widget.accessToken,
          cvId: cv.id,
        ),
      ),
    ),
  );
}


  void _notify(String message, {bool error = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error
            ? const Color(0xFFB94D5F)
            : const Color(0xFF288D78),
      ),
    );
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await _api.getCvs(widget.accessToken);

      if (!mounted) return;

      setState(() {
        _cvs = result;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _error = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  // ======================================
  // CHỌN VÀ TẢI PDF
  // ======================================

  Future<void> _upload() async {
    if (_working) return;

    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        allowMultiple: false,
        withData: true,
      );

      if (!mounted || result == null) return;

      final file = result.files.single;
      final bytes = file.bytes;

      if (!file.name.toLowerCase().endsWith('.pdf')) {
        _notify('Vui lòng chọn file PDF.', error: true);
        return;
      }

      if (file.size > 5 * 1024 * 1024) {
        _notify('CV không được vượt quá 5 MB.', error: true);
        return;
      }

      if (bytes == null || bytes.isEmpty) {
        _notify('Không đọc được file PDF.', error: true);
        return;
      }

      // Kiểm tra chữ ký PDF cơ bản.
      if (bytes.length < 5 || String.fromCharCodes(bytes.take(5)) != '%PDF-') {
        _notify('File được chọn không phải PDF hợp lệ.', error: true);
        return;
      }

      final defaultTitle = file.name.replaceFirst(
        RegExp(r'\.pdf$', caseSensitive: false),
        '',
      );

      final titleController = TextEditingController(text: defaultTitle);

      final title = await showDialog<String>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Đặt tên CV'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  file.name,
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
                const SizedBox(height: 15),
                TextField(
                  controller: titleController,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Tên CV',
                    hintText: 'CV Flutter Developer',
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Hủy'),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.pop(dialogContext, titleController.text.trim());
                },
                child: const Text('Tải lên'),
              ),
            ],
          );
        },
      );

      titleController.dispose();

      if (!mounted || title == null) return;

      if (title.isEmpty) {
        _notify('Tên CV không được để trống.', error: true);
        return;
      }

      setState(() => _working = true);

      await _api.uploadCv(
        token: widget.accessToken,
        title: title,
        fileName: file.name,
        bytes: bytes,
      );

      _notify('Tải CV lên thành công!');

      await _load();
    } catch (error) {
      _notify(error.toString(), error: true);
    } finally {
      if (mounted) {
        setState(() => _working = false);
      }
    }
  }

  // ======================================
  // ĐỔI TÊN CV
  // ======================================

  Future<void> _rename(CvModel cv) async {
    if (_working) return;

    final controller = TextEditingController(text: cv.title);

    final title = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Đổi tên CV'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Tên mới'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, controller.text.trim()),
              child: const Text('Lưu'),
            ),
          ],
        );
      },
    );

    controller.dispose();

    if (!mounted || title == null) return;

    if (title.isEmpty) {
      _notify('Tên CV không được để trống.', error: true);
      return;
    }

    setState(() => _working = true);

    try {
      await _api.renameCv(token: widget.accessToken, cvId: cv.id, title: title);

      _notify('Đã đổi tên CV.');
      await _load();
    } catch (error) {
      _notify(error.toString(), error: true);
    } finally {
      if (mounted) {
        setState(() => _working = false);
      }
    }
  }

  // ======================================
  // XÓA CV
  // ======================================

  Future<void> _delete(CvModel cv) async {
    if (_working) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Xóa CV?'),
          content: Text(
            'Bạn có chắc muốn xóa "${cv.title}"? '
            'Hành động này không thể hoàn tác.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Xóa CV'),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true) return;

    setState(() => _working = true);

    try {
      await _api.deleteCv(token: widget.accessToken, cvId: cv.id);

      _notify('Đã xóa CV.');
      await _load();
    } catch (error) {
      _notify(error.toString(), error: true);
    } finally {
      if (mounted) {
        setState(() => _working = false);
      }
    }
  }

  // ======================================
  // GIAO DIỆN
  // ======================================

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _uploadBanner(),
        const SizedBox(height: 25),

        Row(
          children: [
            const Expanded(
              child: Text(
                'CV của tôi',
                style: TextStyle(
                  color: AppColors.navy,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Làm mới danh sách',
              onPressed: _working ? null : _load,
              icon: const Icon(Icons.refresh_rounded, color: AppColors.blue),
            ),
          ],
        ),

        const SizedBox(height: 8),

        Text(
          _loading
              ? 'Đang tải danh sách CV...'
              : '${_cvs.length} CV trong tài khoản',
          style: const TextStyle(color: AppColors.muted, fontSize: 12),
        ),

        const SizedBox(height: 18),

        if (_loading)
          const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null)
          _messageState(_error!, Icons.error_outline_rounded, retry: true)
        else if (_cvs.isEmpty)
          _messageState(
            'Bạn chưa tải CV nào lên Salio. '
            'Hãy thêm CV PDF để bắt đầu ứng tuyển.',
            Icons.note_add_outlined,
          )
        else
          Column(
            children: [
              for (final cv in _cvs) ...[
                _cvTile(cv),
                const SizedBox(height: 11),
              ],
            ],
          ),
      ],
    );
  }

  Widget _uploadBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF285FC0), Color(0xFF6D9EE8)],
        ),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Wrap(
        spacing: 20,
        runSpacing: 20,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const SizedBox(
            width: 260,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.picture_as_pdf_rounded,
                  color: Colors.white,
                  size: 35,
                ),
                SizedBox(height: 15),
                Text(
                  'CV chuyên nghiệp,\ncơ hội rộng mở',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                  ),
                ),
                SizedBox(height: 9),
                Text(
                  'Tải CV lên để ứng tuyển '
                  'những công việc phù hợp.',
                  style: TextStyle(
                    color: Color(0xFFE2EDFF),
                    height: 1.6,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.blueDark,
            ),
            onPressed: _working ? null : _upload,
            icon: _working
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.upload_file_rounded),
            label: Text(_working ? 'Đang xử lý...' : 'Tải CV lên'),
          ),
        ],
      ),
    );
  }

  Widget _cvTile(CvModel cv) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 55,
              height: 55,
              decoration: BoxDecoration(
                color: const Color(0xFFFFEFF0),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.picture_as_pdf_rounded,
                color: Color(0xFFCB5262),
                size: 28,
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cv.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    cv.uploadedDate,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),

            PopupMenuButton<String>(
              enabled: !_working,
              tooltip: 'Tùy chọn CV',
              icon: const Icon(Icons.more_vert_rounded),
              onSelected: (value) {
                if (value == 'preview') {
                  _preview(cv);
                } else if (value == 'rename') {
                  _rename(cv);
                } else if (value == 'delete') {
                  _delete(cv);
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: 'preview',
                  child: Row(
                    children: [
                      Icon(Icons.visibility_outlined, color: AppColors.blue),
                      SizedBox(width: 10),
                      Text('Xem CV'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'rename',
                  child: Row(
                    children: [
                      Icon(Icons.edit_outlined),
                      SizedBox(width: 10),
                      Text('Đổi tên CV'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline, color: Colors.red),
                      SizedBox(width: 10),
                      Text('Xóa CV'),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _messageState(String message, IconData icon, {bool retry = false}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(30),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Icon(icon, size: 43, color: AppColors.blue),
          const SizedBox(height: 15),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted, height: 1.6),
          ),
          if (retry) ...[
            const SizedBox(height: 14),
            OutlinedButton(onPressed: _load, child: const Text('Thử lại')),
          ],
        ],
      ),
    );
  }
}
