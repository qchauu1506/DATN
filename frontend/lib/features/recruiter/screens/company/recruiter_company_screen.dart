import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../auth/data/auth_api.dart';
import '../../data/recruiter_management_api.dart';

import '../../../candidate/screens/jobs/candidate_company_detail_screen.dart';

import 'company_media_editor.dart';

class RecruiterCompanyScreen extends StatefulWidget {
  final String accessToken;
  final ValueChanged<String>? onOpenJob;

  const RecruiterCompanyScreen({
    super.key,
    required this.accessToken,
    this.onOpenJob,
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
  final _taxCode = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController();

  // Giá trị phải khớp enum companySize của Backend.
  String? _companySize;

  static const Map<String, String> _companySizes = {
    '1-10': '1 - 10 nhân viên',
    '11-50': '11 - 50 nhân viên',
    '51-200': '51 - 200 nhân viên',
    '201-500': '201 - 500 nhân viên',
    '501+': 'Trên 500 nhân viên',
  };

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
    _taxCode.dispose();
    _email.dispose();
    _phone.dispose();
    _city.dispose();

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

        _taxCode.text = _text(company?['taxCode']);
        _email.text = _text(company?['email']);
        _phone.text = _text(company?['phone']);
        _city.text = _text(company?['city']);
        _status = _text(company?['status']);

        // Khôi phục quy mô đã lưu khi mở form chỉnh sửa.
        final size = _text(company?['companySize']);
        _companySize = _companySizes.containsKey(size) ? size : null;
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

  String? _validateCompanyEmail(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(text)) {
      return 'Email công ty không hợp lệ.';
    }
    return null;
  }

  String? _validateCompanyPhone(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    final digits = text.replaceAll(RegExp(r'[^0-9]'), '');
    if (!RegExp(r'^\+?[0-9 ().-]+$').hasMatch(text) ||
        digits.length < 7 || digits.length > 15) {
      return 'Số điện thoại không hợp lệ.';
    }
    return null;
  }

  Widget _formSection(String title, IconData icon, Color color) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 18),
    child: Row(children: [
      Container(padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: color.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, color: color, size: 21)),
      const SizedBox(width: 11),
      Expanded(child: Text(title, style: const TextStyle(color: AppColors.navy,
        fontWeight: FontWeight.w800, fontSize: 17))),
    ]),
  );

  Widget _fieldPair(Widget first, Widget second) => LayoutBuilder(
    builder: (context, box) => box.maxWidth >= 520 && MediaQuery.textScalerOf(context).scale(14) <= 18
      ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: first), const SizedBox(width: 14), Expanded(child: second),
        ])
      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [first, second]),
  );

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

    final companySize = _companySize;
    if (companySize == null || !_companySizes.containsKey(companySize)) {
      _message('Vui lòng chọn quy mô công ty.', error: true);
      return;
    }

    final creating = !_exists;

    final data = <String, dynamic>{
      'name': _name.text.trim(),
      'industry': _industry.text.trim(),
      'companySize': companySize,
      'taxCode': _taxCode.text.trim(),
      'email': _email.text.trim(),
      'phone': _phone.text.trim(),
      'city': _city.text.trim(),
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
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 17),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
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
  // CHỌN QUY MÔ CÔNG TY
  // ==================================================

  Widget _companySizeField() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: DropdownButtonFormField<String>(
        initialValue: _companySize,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Quy mô công ty *',
          prefixIcon: Icon(Icons.groups_outlined),
        ),
        hint: const Text('Chọn số lượng nhân viên'),
        items: _companySizes.entries.map((item) {
          return DropdownMenuItem<String>(
            value: item.key,
            child: Text(item.value),
          );
        }).toList(),
        onChanged: _saving || _status == 'suspended'
            ? null
            : (value) {
                setState(() {
                  _companySize = value;
                });
              },
        validator: (value) {
          if (value == null || !_companySizes.containsKey(value)) {
            return 'Vui lòng chọn quy mô công ty.';
          }
          return null;
        },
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

          _field('Tên công ty', _name, maxLength: 150, validator: (value) {
            if ((value ?? '').trim().length < 2) return 'Tên công ty cần ít nhất 2 ký tự.';
            return null;
          }),
          _field('Ngành nghề / lĩnh vực', _industry, maxLength: 100, validator: (value) {
            if ((value ?? '').trim().length < 2) return 'Vui lòng nhập lĩnh vực.';
            return null;
          }),
          _fieldPair(_companySizeField(), _field('Mã số thuế (không bắt buộc)', _taxCode,
            maxLength: 30, hint: 'Ví dụ: 0123456789')),
          const Divider(height: 25),
          _formSection('Thông tin liên hệ công khai', Icons.contact_mail_outlined, AppColors.green),
          const Text('Email và số điện thoại doanh nghiệp có thể hiển thị cho ứng viên.',
            style: TextStyle(color: AppColors.muted, fontSize: 12)),
          const SizedBox(height: 15),
          _fieldPair(
            _field('Email công ty', _email, maxLength: 254,
              keyboardType: TextInputType.emailAddress, validator: _validateCompanyEmail),
            _field('Số điện thoại', _phone, maxLength: 30,
              keyboardType: TextInputType.phone, validator: _validateCompanyPhone),
          ),
          _field('Tỉnh / Thành phố', _city, maxLength: 150, hint: 'Ví dụ: Đà Nẵng'),
          _field('Địa chỉ công ty', _address, maxLength: 300, lines: 2, validator: (value) {
            if ((value ?? '').trim().length < 5) return 'Vui lòng nhập địa chỉ đầy đủ.';
            return null;
          }),
          _field('Website', _website, maxLength: 300, hint: 'https://example.com',
            keyboardType: TextInputType.url, validator: _validateUrl),
          const Divider(height: 25),
          _formSection('Giới thiệu doanh nghiệp', Icons.description_outlined, AppColors.blue),
          _field('Giới thiệu công ty', _description, lines: 5, maxLength: 5000,
            hint: 'Quy mô, môi trường làm việc, giá trị và lĩnh vực hoạt động...'),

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
        onOpenJob: widget.onOpenJob,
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
            : IconButton(tooltip: 'Quay lại', onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back_rounded)),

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
              maxWidth: 900,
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