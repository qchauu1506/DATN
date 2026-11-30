import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../auth/data/auth_api.dart';
import '../../data/recruiter_management_api.dart';

import '../../../candidate/screens/jobs/candidate_company_detail_screen.dart';

import 'company_media_editor.dart';

class RecruiterCompanyScreen extends StatefulWidget {
  final String accessToken;

  const RecruiterCompanyScreen({
    super.key,
    required this.accessToken,
  });

  @override
  State<RecruiterCompanyScreen> createState() =>
      _RecruiterCompanyScreenState();
}

class _RecruiterCompanyScreenState
    extends State<RecruiterCompanyScreen> {
  final _formKey = GlobalKey<FormState>();

  final _name = TextEditingController();
  final _industry = TextEditingController();
  final _address = TextEditingController();
  final _description = TextEditingController();
  final _website = TextEditingController();
  final _logoUrl = TextEditingController();

  late final RecruiterManagementApi _api;

  bool _loading = true;
  bool _saving = false;
  bool _exists = false;

  // Bổ sung chế độ chỉnh sửa.
  bool _editing = false;

  String _status = '';
  String? _error;

  @override
  void initState() {
    super.initState();

    _api = RecruiterManagementApi(
      widget.accessToken,
    );

    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _industry.dispose();
    _address.dispose();
    _description.dispose();
    _website.dispose();
    _logoUrl.dispose();

    super.dispose();
  }

  String _text(dynamic value) =>
      value?.toString() ?? '';

  // ==================================================
  // THÔNG BÁO
  // ==================================================

  void _message(
    String text, {
    bool error = false,
  }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: error
            ? const Color(0xFFBC5964)
            : const Color(0xFF298A72),
      ),
    );
  }

  // ==================================================
  // LẤY THÔNG TIN CÔNG TY
  // ==================================================

  Future<void> _load() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final company = await _api.getMyCompany();

      if (!mounted) return;

      setState(() {
        _exists = company != null;

        _name.text = _text(company?['name']);

        _industry.text = _text(company?['industry']);

        _address.text = _text(company?['address']);

        _description.text = _text(company?['description']);

        _website.text = _text(company?['website']);

        // Giữ lại dữ liệu logo cũ để tương thích Backend.
        _logoUrl.text = _text(company?['logoUrl']);

        _status = _text(company?['status']);
      });
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  // ==================================================
  // MỞ CHẾ ĐỘ CHỈNH SỬA
  // ==================================================

  Future<void> _openEditor() async {
    if (_saving || _loading) return;

    setState(() {
      _editing = true;
    });

    // Lấy dữ liệu mới nhất trước khi chỉnh sửa.
    await _load();
  }

  // ==================================================
  // QUAY VỀ HỒ SƠ
  // ==================================================

  Future<void> _cancelEditing() async {
    if (_saving || _loading) return;

    setState(() {
      _editing = false;
    });

    // Khôi phục các thông tin văn bản chưa lưu.
    await _load();
  }

  // ==================================================
  // VALIDATE THÔNG TIN
  // ==================================================

  String? _required(String? value) {
    if ((value ?? '').trim().isEmpty) {
      return 'Vui lòng nhập thông tin.';
    }

    return null;
  }

  String? _validateUrl(String? value) {
    final text = (value ?? '').trim();

    if (text.isEmpty) return null;

    final uri = Uri.tryParse(text);

    if (uri == null ||
        !['https', 'http'].contains(uri.scheme) ||
        uri.host.isEmpty) {
      return 'Hãy nhập địa chỉ URL hợp lệ.';
    }

    return null;
  }

  // ==================================================
  // LƯU THÔNG TIN CÔNG TY
  // ==================================================

  Future<void> _save() async {
    if (_saving || _loading) return;

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    if (_status == 'suspended') {
      _message(
        'Công ty đang bị tạm khóa. '
        'Vui lòng liên hệ quản trị viên.',
        error: true,
      );

      return;
    }

    final creating = !_exists;

    final data = <String, dynamic>{
      'name': _name.text.trim(),
      'industry': _industry.text.trim(),
      'address': _address.text.trim(),
      'description': _description.text.trim(),
      'website': _website.text.trim(),

      // Giữ lại field cũ để không ảnh hưởng Backend.
      // Logo mới được tải qua CompanyMediaEditor.
      'logoUrl': _logoUrl.text.trim(),
    };

    setState(() {
      _saving = true;
    });

    try {
      await _api.saveCompany(
        data: data,
        exists: _exists,
      );

      if (!mounted) return;

      _message(
        creating
            ? 'Đã tạo hồ sơ công ty.'
            : 'Đã cập nhật hồ sơ công ty.',
      );

      setState(() {
        // Công ty mới tạo:
        // tiếp tục ở form để bổ sung logo và ảnh bìa.
        //
        // Công ty đã tồn tại:
        // quay về trang xem hồ sơ.
        _editing = creating;
      });

      await _load();
    } on ApiException catch (error) {
      _message(
        error.message,
        error: true,
      );
    } catch (error) {
      _message(
        error.toString(),
        error: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  // ==================================================
  // Ô NHẬP THÔNG TIN
  // ==================================================

  Widget _field(
    String label,
    TextEditingController controller, {
    int lines = 1,
    int maxLength = 300,
    String? hint,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 17),
      child: TextFormField(
        controller: controller,
        maxLines: lines,
        maxLength: maxLength,
        readOnly: _saving || _status == 'suspended',
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          alignLabelWithHint: lines > 1,
        ),
        validator: validator,
      ),
    );
  }

  // ==================================================
  // TIÊU ĐỀ FORM
  // ==================================================

  Widget _formHeader() {
    return Row(
      children: [
        Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            color: const Color(0xFFE8F2FF),
            borderRadius: BorderRadius.circular(17),
          ),
          child: Icon(
            _exists
                ? Icons.edit_note_rounded
                : Icons.apartment_rounded,
            size: 30,
            color: AppColors.blue,
          ),
        ),

        const SizedBox(width: 13),

        Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Text(
                _exists
                    ? 'Chỉnh sửa hồ sơ công ty'
                    : 'Tạo hồ sơ công ty',
                style: const TextStyle(
                  color: AppColors.navy,
                  fontWeight: FontWeight.w800,
                  fontSize: 21,
                ),
              ),

              const SizedBox(height: 4),

              const Text(
                'Quản lý thông tin hiển thị '
                'trong các tin tuyển dụng.',
                style: TextStyle(
                  color: AppColors.muted,
                  fontSize: 12,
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
  // CẢNH BÁO CÔNG TY BỊ KHÓA
  // ==================================================

  Widget _suspendedWarning() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF2E8),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Row(
        children: [
          Icon(
            Icons.lock_outline,
            color: Color(0xFF9C612D),
          ),

          SizedBox(width: 10),

          Expanded(
            child: Text(
              'Công ty đang bị tạm khóa bởi Admin. '
              'Không thể đăng tin mới hoặc cập nhật hồ sơ.',
              style: TextStyle(
                color: Color(0xFF9C612D),
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==================================================
  // FORM CHỈNH SỬA HOẶC TẠO CÔNG TY
  // ==================================================

  Widget _body() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_error != null) {
      return Column(
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            size: 52,
            color: AppColors.muted,
          ),

          const SizedBox(height: 14),

          Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFFB95B66),
            ),
          ),

          const SizedBox(height: 12),

          OutlinedButton(
            onPressed: _load,
            child: const Text('Thử lại'),
          ),
        ],
      );
    }

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          _formHeader(),

          if (_status == 'suspended') ...[
            const SizedBox(height: 17),
            _suspendedWarning(),
          ],

          const SizedBox(height: 27),

          // ============================================
          // TẢI LOGO VÀ ẢNH BÌA TỪ THIẾT BỊ
          // ============================================

          if (_exists && _status != 'suspended') ...[
            CompanyMediaEditor(
              accessToken: widget.accessToken,
            ),

            const SizedBox(height: 27),

            const Divider(),

            const SizedBox(height: 23),
          ],

          // Công ty phải được tạo trước khi tải ảnh.
          if (!_exists) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF2FF),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    color: AppColors.blue,
                  ),

                  SizedBox(width: 10),

                  Expanded(
                    child: Text(
                      'Sau khi tạo hồ sơ công ty, '
                      'bạn có thể tải logo và ảnh bìa '
                      'trực tiếp từ thiết bị.',
                      style: TextStyle(
                        color: AppColors.navy,
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),
          ],

          // ============================================
          // THÔNG TIN DOANH NGHIỆP
          // ============================================

          const Text(
            'Thông tin doanh nghiệp',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.navy,
            ),
          ),

          const SizedBox(height: 6),

          const Text(
            'Cập nhật thông tin chính xác để ứng viên '
            'hiểu rõ hơn về doanh nghiệp của bạn.',
            style: TextStyle(
              fontSize: 13,
              color: AppColors.muted,
              height: 1.5,
            ),
          ),

          const SizedBox(height: 23),

          _field(
            'Tên công ty',
            _name,
            maxLength: 150,
            validator: _required,
          ),

          _field(
            'Ngành nghề / lĩnh vực',
            _industry,
            maxLength: 150,
            validator: _required,
          ),

          _field(
            'Địa chỉ công ty',
            _address,
            maxLength: 300,
            validator: _required,
          ),

          _field(
            'Giới thiệu công ty',
            _description,
            lines: 5,
            maxLength: 3000,
            hint:
                'Quy mô, môi trường làm việc, '
                'giá trị và lĩnh vực hoạt động...',
          ),

          _field(
            'Website',
            _website,
            maxLength: 300,
            hint: 'https://example.com',
            validator: _validateUrl,
          ),

          // Không hiển thị ô nhập URL logo nữa.
          // Logo được cập nhật bằng CompanyMediaEditor.
          // Controller _logoUrl vẫn giữ để bảo toàn dữ liệu.

          const SizedBox(height: 9),

          // ============================================
          // NÚT LƯU
          // ============================================

          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              onPressed:
                  _saving || _status == 'suspended'
                      ? null
                      : _save,
              icon: _saving
                  ? const SizedBox(
                      height: 17,
                      width: 17,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(
                      Icons.save_outlined,
                    ),
              label: Text(
                _saving
                    ? 'Đang lưu...'
                    : _exists
                        ? 'Lưu thay đổi'
                        : 'Tạo công ty',
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.blue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),

          // ============================================
          // NÚT QUAY VỀ HỒ SƠ
          // ============================================

          if (_exists && _editing) ...[
            const SizedBox(height: 12),

            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton.icon(
                onPressed:
                    _saving ? null : _cancelEditing,
                icon: const Icon(
                  Icons.arrow_back_rounded,
                ),
                label: const Text(
                  'Quay về hồ sơ',
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.blue,
                  shape: RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ==================================================
  // GIAO DIỆN CHÍNH
  // ==================================================

  @override
  Widget build(BuildContext context) {
    // Khi đã có công ty:
    // Mặc định hiển thị hồ sơ giống Candidate.
    if (_exists &&
        !_editing &&
        !_loading &&
        _error == null) {
      return CandidateCompanyDetailScreen.owner(
        accessToken: widget.accessToken,
        onEdit: _openEditor,
      );
    }

    // Khi chưa có công ty hoặc đang chỉnh sửa:
    // Hiển thị form quản lý thông tin.
    return Scaffold(
      backgroundColor: AppColors.background,

      appBar: AppBar(
        title: Text(
          _exists && _editing
              ? 'Chỉnh sửa hồ sơ'
              : 'Hồ sơ công ty',
        ),
        backgroundColor: Colors.white,
        automaticallyImplyLeading: false,

        leading: _exists && _editing
            ? IconButton(
                tooltip: 'Quay về hồ sơ',
                onPressed: _saving || _loading
                    ? null
                    : _cancelEditing,
                icon: const Icon(
                  Icons.arrow_back_rounded,
                ),
              )
            : null,

        actions: [
          IconButton(
            tooltip: 'Tải lại',
            onPressed: _loading || _saving
                ? null
                : _load,
            icon: const Icon(
              Icons.refresh_rounded,
            ),
          ),
        ],
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 720,
            ),
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppColors.border,
                ),
              ),
              child: _body(),
            ),
          ),
        ),
      ),
    );
  }
}