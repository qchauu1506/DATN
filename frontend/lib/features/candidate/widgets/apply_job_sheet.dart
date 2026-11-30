
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/data/auth_api.dart';
import '../data/application_api.dart';
import '../data/candidate_api.dart';
import '../data/candidate_profile_data.dart';
import '../data/cv_api.dart';
import '../data/cv_model.dart';
import '../data/job_model.dart';
import '../screens/profile/cv_preview_screen.dart';

class ApplySheetResult {
  final String message;

  const ApplySheetResult(this.message);
}

class ApplyJobSheet extends StatefulWidget {
  final JobModel job;
  final String accessToken;
  final VoidCallback onOpenCv;

  final String fallbackName;
  final String fallbackEmail;

  const ApplyJobSheet({
    super.key,
    required this.job,
    required this.accessToken,
    required this.onOpenCv,
    this.fallbackName = '',
    this.fallbackEmail = '',
  });

  @override
  State<ApplyJobSheet> createState() =>
      _ApplyJobSheetState();
}

class _ApplyJobSheetState extends State<ApplyJobSheet> {
  final _formKey = GlobalKey<FormState>();

  final _fullName = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _targetLocation = TextEditingController();
  final _letter = TextEditingController();

  final _cvApi = CvApi();
  final _applicationApi = ApplicationApi();

  late final CandidateApi _candidateApi;

  List<CvModel> _cvs = [];
  List<String> _preferredLocations = [];

  String? _selectedCvId;
  String? _cvError;
  String? _profileWarning;
  String? _submitError;

  bool _loading = true;
  bool _submitting = false;
  bool _profileExists = false;
  bool _saveAsDefault = false;

  @override
  void initState() {
    super.initState();

    _candidateApi = CandidateApi(widget.accessToken);

    _fullName.text = widget.fallbackName;
    _email.text = widget.fallbackEmail;
    _targetLocation.text = widget.job.location;

    _load();
  }

  @override
  void dispose() {
    _fullName.dispose();
    _email.dispose();
    _phone.dispose();
    _targetLocation.dispose();
    _letter.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _cvError = null;
      _profileWarning = null;
    });

    try {
      final profileResponse = await _candidateApi.getOptional(
        '/api/candidate-profiles/me',
      );

      final profile = CandidateProfileData.fromApi(
        profileResponse,
        fallbackName: widget.fallbackName,
        fallbackEmail: widget.fallbackEmail,
      );

      if (!mounted) return;

      setState(() {
        _profileExists = profileResponse != null;
        _fullName.text = profile.fullName;
        _email.text = profile.contactEmail;
        _phone.text = profile.phone;
        _preferredLocations = profile.preferredLocations;

        if (widget.job.location.trim().isEmpty &&
            _preferredLocations.isNotEmpty) {
          _targetLocation.text =
              _preferredLocations.first;
        }
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _profileWarning =
            'Không tải được thông tin mặc định. '
            'Bạn vẫn có thể nhập thủ công.';
      });
    }

    try {
      final result = await _cvApi.getCvs(
        widget.accessToken,
      );

      if (!mounted) return;

      setState(() {
        _cvs = result;

        if (result.isNotEmpty &&
            !result.any(
              (cv) => cv.id == _selectedCvId,
            )) {
          _selectedCvId = result.first.id;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _cvError = error.toString());
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void _openCvManager() {
    Navigator.of(context).pop();
    widget.onOpenCv();
  }

  Future<void> _previewCv(CvModel cv) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => CvPreviewScreen(
          title: cv.title,
          pdfFuture: _cvApi.getCvPdf(
            token: widget.accessToken,
            cvId: cv.id,
          ),
        ),
      ),
    );
  }

  String? _validatePhone(String? value) {
    final text = (value ?? '').replaceAll(
      RegExp(r'[\s\-\(\)]'),
      '',
    );

    if (!RegExp(r'^\+?[0-9]{9,15}$').hasMatch(text)) {
      return 'Vui lòng nhập số điện thoại hợp lệ.';
    }

    return null;
  }

  Future<void> _submit() async {
    if (_submitting || _loading) return;

    if (_selectedCvId == null) {
      setState(() {
        _submitError = 'Bạn cần chọn CV trước khi ứng tuyển.';
      });
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _submitting = true;
      _submitError = null;
    });

    try {
      // BƯỚC 1: GỬI ĐƠN VỚI THÔNG TIN RIÊNG.
      await _applicationApi.apply(
        token: widget.accessToken,
        jobId: widget.job.id,
        cvId: _selectedCvId!,
        fullName: _fullName.text,
        email: _email.text,
        phone: _phone.text,
        targetLocation: _targetLocation.text,
        coverLetter: _letter.text,
      );

      String message = 'Ứng tuyển thành công!';

      // BƯỚC 2: CHỈ CẬP NHẬT MẶC ĐỊNH NẾU ĐƯỢC CHỌN.
      if (_saveAsDefault && _profileExists) {
        try {
          await _candidateApi.patch(
            '/api/candidate-profiles/me',
            {
              'fullName': _fullName.text.trim(),
              'contactEmail': _email.text.trim(),
              'phone': _phone.text.trim(),
            },
          );

          message =
              'Ứng tuyển thành công! '
              'Đã cập nhật thông tin liên hệ mặc định.';
        } catch (_) {
          // Không gửi lại đơn vì đơn đã được tạo.
          message =
              'Đã gửi đơn thành công, nhưng chưa cập nhật '
              'được thông tin mặc định. '
              'Bạn có thể sửa tại mục Cá nhân.';
        }
      }

      if (!mounted) return;

      Navigator.of(context).pop(
        ApplySheetResult(message),
      );
    } on ApiException catch (error) {
      if (!mounted) return;

      setState(() => _submitError = error.message);
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _submitError = 'Không thể gửi đơn: $error';
      });
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Widget _sectionTitle(
    String text,
    IconData icon,
  ) {
    return Row(
      children: [
        Icon(icon, color: AppColors.blue),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: AppColors.navy,
              fontWeight: FontWeight.w800,
              fontSize: 17,
            ),
          ),
        ),
      ],
    );
  }

  Widget _cvOption(CvModel cv) {
    final selected = _selectedCvId == cv.id;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: selected
            ? const Color(0xFFEDF5FF)
            : Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: selected
              ? AppColors.blue
              : AppColors.border,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: _submitting
                  ? null
                  : () => setState(() {
                        _selectedCvId = cv.id;
                      }),
              borderRadius: BorderRadius.circular(15),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Icon(
                      Icons.picture_as_pdf_outlined,
                      color: Color(0xFFCC5967),
                      size: 27,
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Text(
                            cv.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.navy,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            cv.uploadedDate,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      selected
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      color: selected
                          ? AppColors.blue
                          : AppColors.muted,
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Xem trước PDF',
            onPressed:
                _submitting ? null : () => _previewCv(cv),
            icon: const Icon(
              Icons.visibility_outlined,
              color: AppColors.blue,
            ),
          ),
          const SizedBox(width: 5),
        ],
      ),
    );
  }

  Widget _cvSection() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(22),
        child: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_cvError != null) {
      return Column(
        children: [
          Text(
            _cvError!,
            style: const TextStyle(color: Colors.red),
          ),
          TextButton(
            onPressed: _load,
            child: const Text('Thử lại'),
          ),
        ],
      );
    }

    if (_cvs.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFFF0F6FF),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          children: [
            const Icon(
              Icons.upload_file_outlined,
              color: AppColors.blue,
              size: 38,
            ),
            const SizedBox(height: 9),
            const Text('Bạn chưa có CV PDF.'),
            const SizedBox(height: 13),
            FilledButton.icon(
              onPressed: _openCvManager,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Tải CV lên'),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        for (final cv in _cvs) _cvOption(cv),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _openCvManager,
            icon: const Icon(Icons.folder_open_outlined),
            label: const Text('Quản lý CV'),
          ),
        ),
      ],
    );
  }

  Widget _contactField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: maxLines == 1 ? Icon(icon) : null,
        alignLabelWithHint: maxLines > 1,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final screenHeight = MediaQuery.sizeOf(context).height;

    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: screenHeight * 0.90,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(28),
          ),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 17, 20, 30),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 650),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Ứng tuyển công việc',
                            style: TextStyle(
                              color: AppColors.navy,
                              fontWeight: FontWeight.w800,
                              fontSize: 24,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: _submitting
                              ? null
                              : () => Navigator.pop(context),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),

                    const SizedBox(height: 7),

                    Text(
                      widget.job.title,
                      style: const TextStyle(
                        color: AppColors.blueDark,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),

                    Text(
                      widget.job.companyName,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 13,
                      ),
                    ),

                    const SizedBox(height: 25),

                    _sectionTitle(
                      '1. CV gửi nhà tuyển dụng',
                      Icons.description_outlined,
                    ),

                    const SizedBox(height: 13),

                    _cvSection(),

                    const SizedBox(height: 23),

                    _sectionTitle(
                      '2. Thông tin liên hệ',
                      Icons.contact_mail_outlined,
                    ),

                    const SizedBox(height: 9),

                    const Text(
                      'Thông tin được điền sẵn từ hồ sơ cá nhân. '
                      'Bạn có thể sửa riêng cho lần ứng tuyển này.',
                      style: TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        height: 1.6,
                      ),
                    ),

                    if (_profileWarning != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        _profileWarning!,
                        style: const TextStyle(
                          color: Color(0xFFB77A26),
                          fontSize: 12,
                        ),
                      ),
                    ],

                    const SizedBox(height: 15),

                    _contactField(
                      controller: _fullName,
                      label: 'Họ và tên',
                      icon: Icons.person_outline,
                      validator: (v) {
                        final text = (v ?? '').trim();
                        if (text.length < 2 ||
                            text.length > 120) {
                          return 'Họ tên phải có 2–120 ký tự.';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 13),

                    _contactField(
                      controller: _email,
                      label: 'Email liên hệ',
                      icon: Icons.mail_outline,
                      keyboardType: TextInputType.emailAddress,
                      validator: (v) {
                        final text = (v ?? '').trim();

                        if (!RegExp(
                          r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                        ).hasMatch(text)) {
                          return 'Email không hợp lệ.';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 13),

                    _contactField(
                      controller: _phone,
                      label: 'Số điện thoại liên hệ',
                      icon: Icons.phone_outlined,
                      keyboardType: TextInputType.phone,
                      validator: _validatePhone,
                    ),

                    const SizedBox(height: 13),

                    _contactField(
                      controller: _targetLocation,
                      label: 'Nơi muốn làm việc cho tin này',
                      icon: Icons.location_on_outlined,
                      validator: (v) =>
                          (v ?? '').trim().length > 200
                              ? 'Tối đa 200 ký tự.'
                              : null,
                    ),

                    if (_preferredLocations.isNotEmpty) ...[
                      const SizedBox(height: 9),
                      const Text(
                        'Chọn nhanh từ hồ sơ:',
                        style: TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Wrap(
                        spacing: 7,
                        runSpacing: 6,
                        children: [
                          for (final place in _preferredLocations)
                            ActionChip(
                              label: Text(place),
                              onPressed: _submitting
                                  ? null
                                  : () {
                                      setState(() {
                                        _targetLocation.text = place;
                                      });
                                    },
                            ),
                        ],
                      ),
                    ],

                    const SizedBox(height: 18),

                    Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F7FF),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: CheckboxListTile(
                        value: _saveAsDefault,
                        onChanged: !_profileExists || _submitting
                            ? null
                            : (value) {
                                setState(() {
                                  _saveAsDefault = value ?? false;
                                });
                              },
                        title: const Text(
                          'Lưu thông tin liên hệ làm mặc định',
                          style: TextStyle(
                            color: AppColors.navy,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        subtitle: Text(
                          _profileExists
                              ? 'Cập nhật họ tên, email liên hệ và '
                                  'SĐT trong hồ sơ cá nhân. '
                                  'Không thay đổi những đơn đã nộp.'
                              : 'Bạn cần tạo hồ sơ tại mục '
                                  'Cá nhân trước khi dùng tùy chọn này.',
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 11,
                            height: 1.5,
                          ),
                        ),
                        controlAffinity:
                            ListTileControlAffinity.leading,
                      ),
                    ),

                    const SizedBox(height: 25),

                    _sectionTitle(
                      '3. Thư giới thiệu',
                      Icons.edit_note_outlined,
                    ),

                    const SizedBox(height: 13),

                    TextFormField(
                      controller: _letter,
                      maxLines: 4,
                      maxLength: 1000,
                      decoration: const InputDecoration(
                        hintText:
                            'Xin chào nhà tuyển dụng, '
                            'tôi quan tâm đến vị trí này vì...',
                        alignLabelWithHint: true,
                      ),
                    ),

                    if (_submitError != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFEFF1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _submitError!,
                          style: const TextStyle(
                            color: Color(0xFFB45462),
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 14),

                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _submitting || _loading
                            ? null
                            : _submit,
                        icon: _submitting
                            ? const SizedBox(
                                height: 17,
                                width: 17,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.send_rounded),
                        label: Text(
                          _submitting
                              ? 'Đang gửi đơn...'
                              : 'Xác nhận ứng tuyển',
                        ),
                      ),
                    ),

                    const SizedBox(height: 10),

                    const Center(
                      child: Text(
                        'Hãy kiểm tra lại CV và thông tin liên hệ '
                        'trước khi gửi.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
