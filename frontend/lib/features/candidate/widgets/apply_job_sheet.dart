
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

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

  // ======================================
  // TRẠNG THÁI BỔ SUNG CHO UPLOAD CV
  // ======================================

  bool _uploadingCv = false;
  bool _refreshingCvs = false;

  String? _uploadError;
  String? _cvNotice;
  String? _pendingUploadedId;

  bool get _busy =>
      _loading ||
      _submitting ||
      _uploadingCv ||
      _refreshingCvs;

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

  // ======================================
  // TẢI THÔNG TIN CÁ NHÂN VÀ CV
  // ======================================

  Future<void> _load() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
      _cvError = null;
      _profileWarning = null;
    });

    try {
      final profileResponse =
          await _candidateApi.getOptional(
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

        _preferredLocations =
            profile.preferredLocations;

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
      await _reloadCvList(autoSelect: true);
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  // ======================================
  // TẢI LẠI RIÊNG DANH SÁCH CV
  // KHÔNG GHI ĐÈ THÔNG TIN ĐANG NHẬP
  // ======================================

  Future<void> _reloadCvList({
    bool autoSelect = false,
  }) async {
    if (!mounted) return;

    setState(() {
      _refreshingCvs = true;
      _cvError = null;
    });

    try {
      final result = await _cvApi.getCvs(
        widget.accessToken,
      );

      if (!mounted) return;

      setState(() {
        _cvs = result;

        final uploadedId = _pendingUploadedId;

        if (uploadedId != null &&
            result.any((cv) => cv.id == uploadedId)) {
          _selectedCvId = uploadedId;
          _pendingUploadedId = null;

          _cvNotice =
              'CV mới đã được chọn để ứng tuyển.';
        } else if (!result.any(
          (cv) => cv.id == _selectedCvId,
        )) {
          _selectedCvId =
              autoSelect && result.isNotEmpty
                  ? result.first.id
                  : null;
        }
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _cvError = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() => _refreshingCvs = false);
      }
    }
  }

  // ======================================
  // MỞ KHO QUẢN LÝ CV
  // GIỮ NGUYÊN CHỨC NĂNG CŨ
  // ======================================

  void _openCvManager() {
    if (_busy) return;

    Navigator.of(context).pop();

    widget.onOpenCv();
  }

  // ======================================
  // XEM TRƯỚC CV
  // ======================================

  Future<void> _previewCv(CvModel cv) async {
    if (_busy) return;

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

  // ======================================
  // HỘP THOẠI ĐẶT TÊN CV
  // ======================================

  Future<String?> _askCvTitle(
    String fileName,
  ) async {
    final defaultTitle = fileName.replaceFirst(
      RegExp(r'\.pdf$', caseSensitive: false),
      '',
    );

    String title = defaultTitle;

    return showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(23),
          ),

          title: const Row(
            children: [
              Icon(
                Icons.picture_as_pdf_rounded,
                color: Color(0xFFCC5967),
              ),

              SizedBox(width: 10),

              Expanded(
                child: Text('Đặt tên CV'),
              ),
            ],
          ),

          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [
              Text(
                fileName,
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 12,
                ),
              ),

              const SizedBox(height: 15),

              TextFormField(
                initialValue: defaultTitle,
                autofocus: true,

                onChanged: (value) {
                  title = value;
                },

                decoration: const InputDecoration(
                  labelText: 'Tên CV',
                  hintText: 'CV Flutter Developer',
                ),
              ),

              const SizedBox(height: 12),

              const Text(
                'CV mới sẽ được lưu trong kho CV cá nhân '
                'để bạn có thể sử dụng lại.',
                style: TextStyle(
                  color: AppColors.muted,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
            ],
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Hủy'),
            ),

            FilledButton.icon(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  title.trim(),
                );
              },

              icon: const Icon(
                Icons.cloud_upload_outlined,
              ),

              label: const Text('Tải lên'),
            ),
          ],
        );
      },
    );
  }

  // ======================================
  // TẢI CV TRỰC TIẾP TỪ THIẾT BỊ
  // ======================================

  Future<void> _uploadCv() async {
    if (_busy) return;

    setState(() {
      _uploadingCv = true;
      _uploadError = null;
      _cvNotice = null;
      _submitError = null;
    });

    try {
      // Sử dụng cú pháp FilePicker hiện tại
      // giống CvManagerScreen.
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        allowMultiple: false,
        withData: true,
      );

      if (!mounted) return;

      if (result == null || result.files.isEmpty) {
        return;
      }

      final file = result.files.single;
      final bytes = file.bytes;

      if (!file.name.toLowerCase().endsWith('.pdf')) {
        throw const ApiException(
          'Vui lòng chọn file PDF.',
        );
      }

      if (file.size > 5 * 1024 * 1024) {
        throw const ApiException(
          'CV không được vượt quá 5 MB.',
        );
      }

      if (bytes == null || bytes.isEmpty) {
        throw const ApiException(
          'Không đọc được file PDF.',
        );
      }

      if (bytes.length < 5 ||
          String.fromCharCodes(bytes.take(5)) != '%PDF-') {
        throw const ApiException(
          'File được chọn không phải PDF hợp lệ.',
        );
      }

      final title = await _askCvTitle(file.name);

      if (!mounted || title == null) return;

      if (title.trim().isEmpty) {
        throw const ApiException(
          'Tên CV không được để trống.',
        );
      }

      // Không giữ lựa chọn cũ khi người dùng
      // đã xác nhận muốn tải CV mới.
      setState(() {
        _selectedCvId = null;
        _pendingUploadedId = null;
      });

      final uploadedId =
          await _cvApi.uploadCvAndGetId(
        token: widget.accessToken,
        title: title,
        fileName: file.name,
        bytes: bytes,
      );

      if (!mounted) return;

      setState(() {
        _pendingUploadedId = uploadedId;

        _cvNotice =
            'Đã tải CV "$title" lên. '
            'Hãy kiểm tra và chọn CV vừa tải.';
      });

      // Chỉ tải lại CV, không tải lại hồ sơ cá nhân.
      await _reloadCvList();

    } on ApiException catch (error) {
      if (!mounted) return;

      setState(() {
        _uploadError = error.message;
      });

    } catch (error) {
      if (!mounted) return;

      setState(() {
        _uploadError = 'Không thể tải CV: $error';
      });

    } finally {
      if (mounted) {
        setState(() {
          _uploadingCv = false;
        });
      }
    }
  }

  // ======================================
  // KIỂM TRA SỐ ĐIỆN THOẠI
  // ======================================

  String? _validatePhone(String? value) {
    final text = (value ?? '').replaceAll(
      RegExp(r'[\s\-\(\)]'),
      '',
    );

    if (!RegExp(r'^\+?[0-9]{9,15}$')
        .hasMatch(text)) {
      return 'Vui lòng nhập số điện thoại hợp lệ.';
    }

    return null;
  }

  // ======================================
  // GỬI ĐƠN ỨNG TUYỂN
  // ======================================

  Future<void> _submit() async {
    if (_busy) return;

    if (_selectedCvId == null ||
        !_cvs.any((cv) => cv.id == _selectedCvId)) {
      setState(() {
        _submitError =
            'Bạn cần chọn CV trước khi ứng tuyển.';
      });

      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() {
      _submitting = true;
      _submitError = null;
    });

    // Chụp lại thông tin của lần ứng tuyển này.
    final fullName = _fullName.text;
    final email = _email.text;
    final phone = _phone.text;
    final targetLocation = _targetLocation.text;
    final coverLetter = _letter.text;
    final cvId = _selectedCvId!;
    final saveAsDefault = _saveAsDefault;

    try {
      // BƯỚC 1: GỬI ĐƠN VỚI THÔNG TIN RIÊNG.
      await _applicationApi.apply(
        token: widget.accessToken,
        jobId: widget.job.id,
        cvId: cvId,
        fullName: fullName,
        email: email,
        phone: phone,
        targetLocation: targetLocation,
        coverLetter: coverLetter,
      );

      String message = 'Ứng tuyển thành công!';

      // BƯỚC 2: CHỈ CẬP NHẬT MẶC ĐỊNH
      // NẾU ĐƯỢC NGƯỜI DÙNG CHỌN.
      if (saveAsDefault && _profileExists) {
        try {
          await _candidateApi.patch(
            '/api/candidate-profiles/me',
            {
              'fullName': fullName.trim(),
              'contactEmail': email.trim(),
              'phone': phone.trim(),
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

      setState(() {
        _submitError = error.message;
      });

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

  // ======================================
  // HEADER ỨNG TUYỂN
  // ======================================

  Widget _jobHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(19),

      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFFE7F0FF),
            Color(0xFFF5F9FF),
          ],
        ),

        borderRadius: BorderRadius.circular(21),

        border: Border.all(
          color: const Color(0xFFDDE9FA),
        ),
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          Row(
            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [
              Container(
                width: 56,
                height: 56,

                decoration: BoxDecoration(
                  color: Colors.white,

                  borderRadius:
                      BorderRadius.circular(16),
                ),

                child: const Icon(
                  Icons.business_center_outlined,
                  color: AppColors.blue,
                  size: 29,
                ),
              ),

              const SizedBox(width: 13),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,

                  children: [
                    const Text(
                      'CƠ HỘI NGHỀ NGHIỆP',
                      style: TextStyle(
                        color: AppColors.blue,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),

                    const SizedBox(height: 6),

                    Text(
                      widget.job.title,
                      style: const TextStyle(
                        color: AppColors.navy,
                        fontWeight: FontWeight.w800,
                        fontSize: 19,
                        height: 1.4,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      widget.job.companyName,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (widget.job.location.trim().isNotEmpty) ...[
            const SizedBox(height: 13),

            Row(
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  color: AppColors.blue,
                  size: 18,
                ),

                const SizedBox(width: 6),

                Expanded(
                  child: Text(
                    widget.job.location,
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ],

          const SizedBox(height: 15),

          const Divider(
            color: Color(0xFFD6E4F7),
          ),

          const SizedBox(height: 8),

          const Text(
            'Một bước nhỏ hôm nay, '
            'một cơ hội nghề nghiệp mới ngày mai.',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 12,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  // ======================================
  // TIÊU ĐỀ TỪNG PHẦN
  // ======================================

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

  // ======================================
  // THÔNG BÁO
  // ======================================

  Widget _notice(
    String message, {
    bool error = false,
  }) {
    final color = error
        ? const Color(0xFFB45462)
        : const Color(0xFF288D78);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),

      decoration: BoxDecoration(
        color: error
            ? const Color(0xFFFFEFF1)
            : const Color(0xFFE8F6EF),

        borderRadius: BorderRadius.circular(12),
      ),

      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          Icon(
            error
                ? Icons.error_outline
                : Icons.check_circle_outline,

            color: color,
            size: 21,
          ),

          const SizedBox(width: 9),

          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: color,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ======================================
  // CV CÓ SẴN TRONG TÀI KHOẢN
  // ======================================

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
              onTap: _busy
                  ? null
                  : () {
                      setState(() {
                        _selectedCvId = cv.id;
                        _pendingUploadedId = null;
                        _submitError = null;
                      });
                    },

              borderRadius: BorderRadius.circular(15),

              child: Padding(
                padding: const EdgeInsets.all(12),

                child: Row(
                  children: [
                    Container(
                      width: 43,
                      height: 47,

                      decoration: BoxDecoration(
                        color: const Color(0xFFFFEFF1),

                        borderRadius:
                            BorderRadius.circular(11),
                      ),

                      child: const Icon(
                        Icons.picture_as_pdf_outlined,
                        color: Color(0xFFCC5967),
                        size: 25,
                      ),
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
                            overflow:
                                TextOverflow.ellipsis,

                            style: const TextStyle(
                              color: AppColors.navy,
                              fontWeight:
                                  FontWeight.w700,
                            ),
                          ),

                          const SizedBox(height: 4),

                          Text(
                            cv.uploadedDate,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.muted,
                            ),
                          ),

                          if (selected) ...[
                            const SizedBox(height: 5),

                            const Text(
                              'CV được chọn',
                              style: TextStyle(
                                color: AppColors.blue,
                                fontSize: 11,
                                fontWeight:
                                    FontWeight.w700,
                              ),
                            ),
                          ],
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

            onPressed: _busy
                ? null
                : () => _previewCv(cv),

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

  // ======================================
  // KHUNG TẢI CV TỪ THIẾT BỊ
  // ======================================

  Widget _uploadCvCard() {
    return Material(
      color: const Color(0xFFF0F6FF),

      borderRadius: BorderRadius.circular(18),

      child: InkWell(
        onTap: _busy ? null : _uploadCv,

        borderRadius: BorderRadius.circular(18),

        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(17),

          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),

            border: Border.all(
              color: const Color(0xFFBDD5F3),
            ),
          ),

          child: Row(
            children: [
              Container(
                width: 53,
                height: 53,

                decoration: BoxDecoration(
                  color: Colors.white,

                  borderRadius:
                      BorderRadius.circular(15),
                ),

                child: _uploadingCv
                    ? const Padding(
                        padding: EdgeInsets.all(15),
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                        ),
                      )
                    : const Icon(
                        Icons.cloud_upload_outlined,
                        color: AppColors.blue,
                        size: 28,
                      ),
              ),

              const SizedBox(width: 13),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,

                  children: [
                    Text(
                      _uploadingCv
                          ? 'Đang xử lý CV...'
                          : 'Tải CV từ thiết bị',

                      style: const TextStyle(
                        color: AppColors.blueDark,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),

                    const SizedBox(height: 6),

                    const Text(
                      'Chọn file PDF mới để ứng tuyển.',
                      style: TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),

                    const SizedBox(height: 4),

                    const Text(
                      'PDF · Tối đa 5 MB',
                      style: TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 5),

              const Icon(
                Icons.add_circle_outline,
                color: AppColors.blue,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ======================================
  // KHU VỰC CHỌN CV
  // ======================================

  Widget _cvSection() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(22),
        child: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        // PHƯƠNG THỨC 1:
        // SỬ DỤNG CV CÓ SẴN.
        const Text(
          'Chọn CV có sẵn',
          style: TextStyle(
            color: AppColors.navy,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),

        const SizedBox(height: 7),

        const Text(
          'Sử dụng CV đã được lưu trong tài khoản.',
          style: TextStyle(
            color: AppColors.muted,
            fontSize: 12,
          ),
        ),

        const SizedBox(height: 13),

        if (_refreshingCvs)
          const LinearProgressIndicator(),

        if (_cvError != null) ...[
          _notice(
            _cvError!,
            error: true,
          ),

          TextButton.icon(
            onPressed: _busy
                ? null
                : () => _reloadCvList(),

            icon: const Icon(Icons.refresh_rounded),

            label: const Text('Tải lại danh sách CV'),
          ),

        ] else if (_cvs.isEmpty) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),

            decoration: BoxDecoration(
              color: const Color(0xFFF5F7FC),

              borderRadius:
                  BorderRadius.circular(15),
            ),

            child: const Column(
              children: [
                Icon(
                  Icons.folder_open_outlined,
                  color: AppColors.muted,
                  size: 37,
                ),

                SizedBox(height: 9),

                Text(
                  'Bạn chưa có CV PDF.',
                  style: TextStyle(
                    color: AppColors.navy,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                SizedBox(height: 7),

                Text(
                  'Bạn có thể tải CV mới ngay bên dưới.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),

        ] else ...[
          for (final cv in _cvs)
            _cvOption(cv),
        ],

        const SizedBox(height: 16),

        const Row(
          children: [
            Expanded(child: Divider()),

            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 12,
              ),

              child: Text(
                'HOẶC',
                style: TextStyle(
                  color: AppColors.muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),

            Expanded(child: Divider()),
          ],
        ),

        const SizedBox(height: 16),

        // PHƯƠNG THỨC 2:
        // TẢI CV TỪ THIẾT BỊ.
        _uploadCvCard(),

        if (_uploadError != null) ...[
          const SizedBox(height: 12),

          _notice(
            _uploadError!,
            error: true,
          ),
        ],

        if (_cvNotice != null) ...[
          const SizedBox(height: 12),

          _notice(_cvNotice!),
        ],

        const SizedBox(height: 8),

        // GIỮ LẠI NÚT QUẢN LÝ CV CŨ.
        Align(
          alignment: Alignment.centerRight,

          child: Wrap(
            spacing: 5,
            runSpacing: 5,

            children: [
              TextButton.icon(
                onPressed: _busy
                    ? null
                    : () => _reloadCvList(),

                icon: const Icon(
                  Icons.refresh_rounded,
                ),

                label: const Text('Làm mới'),
              ),

              TextButton.icon(
                onPressed: _busy
                    ? null
                    : _openCvManager,

                icon: const Icon(
                  Icons.folder_open_outlined,
                ),

                label: const Text('Quản lý CV'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ======================================
  // THÔNG TIN LIÊN HỆ
  // ======================================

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

      readOnly: _loading || _submitting,

      decoration: InputDecoration(
        labelText: label,

        prefixIcon:
            maxLines == 1 ? Icon(icon) : null,

        alignLabelWithHint: maxLines > 1,
      ),
    );
  }

  // ======================================
  // GIAO DIỆN CHÍNH
  // ======================================

  @override
  Widget build(BuildContext context) {
    final keyboard =
        MediaQuery.viewInsetsOf(context).bottom;

    final screenHeight =
        MediaQuery.sizeOf(context).height;

    return PopScope(
      canPop: !_submitting && !_uploadingCv,

      child: Padding(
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
            padding: const EdgeInsets.fromLTRB(
              20,
              17,
              20,
              30,
            ),

            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 650,
                ),

                child: Form(
                  key: _formKey,

                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,

                    children: [
                      // ==================================
                      // THANH KÉO VÀ TIÊU ĐỀ
                      // ==================================

                      Center(
                        child: Container(
                          width: 42,
                          height: 4,

                          decoration: BoxDecoration(
                            color: const Color(0xFFDDE5EF),

                            borderRadius:
                                BorderRadius.circular(8),
                          ),
                        ),
                      ),

                      const SizedBox(height: 13),

                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Ứng tuyển công việc',

                              style: TextStyle(
                                color: AppColors.navy,
                                fontWeight:
                                    FontWeight.w800,
                                fontSize: 24,
                              ),
                            ),
                          ),

                          IconButton(
                            onPressed: _busy
                                ? null
                                : () => Navigator.pop(context),

                            icon: const Icon(
                              Icons.close_rounded,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      _jobHeader(),

                      const SizedBox(height: 25),

                      // ==================================
                      // 1. CV GỬI NHÀ TUYỂN DỤNG
                      // ==================================

                      _sectionTitle(
                        '1. CV gửi nhà tuyển dụng',
                        Icons.description_outlined,
                      ),

                      const SizedBox(height: 16),

                      _cvSection(),

                      const SizedBox(height: 23),

                      const Divider(),

                      const SizedBox(height: 17),

                      // ==================================
                      // 2. THÔNG TIN LIÊN HỆ
                      // ==================================

                      _sectionTitle(
                        '2. Thông tin liên hệ',
                        Icons.contact_mail_outlined,
                      ),

                      const SizedBox(height: 9),

                      const Text(
                        'Thông tin được điền sẵn '
                        'từ hồ sơ cá nhân. '
                        'Bạn có thể sửa riêng cho '
                        'lần ứng tuyển này.',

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
                          final text =
                              (v ?? '').trim();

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

                        keyboardType:
                            TextInputType.emailAddress,

                        validator: (v) {
                          final text =
                              (v ?? '').trim();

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

                        keyboardType:
                            TextInputType.phone,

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

                      // ĐỊA ĐIỂM ĐÃ LƯU TRONG HỒ SƠ.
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
                            for (final place
                                in _preferredLocations)
                              ActionChip(
                                label: Text(place),

                                onPressed: _busy
                                    ? null
                                    : () {
                                        setState(() {
                                          _targetLocation.text =
                                              place;
                                        });
                                      },
                              ),
                          ],
                        ),
                      ],

                      const SizedBox(height: 18),

                      // ==================================
                      // LƯU THÔNG TIN MẶC ĐỊNH
                      // ==================================

                      Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F7FF),

                          borderRadius:
                              BorderRadius.circular(15),
                        ),

                        child: CheckboxListTile(
                          value: _saveAsDefault,

                          onChanged:
                              !_profileExists || _busy
                                  ? null
                                  : (value) {
                                      setState(() {
                                        _saveAsDefault =
                                            value ?? false;
                                      });
                                    },

                          title: const Text(
                            'Lưu thông tin liên hệ '
                            'làm mặc định',

                            style: TextStyle(
                              color: AppColors.navy,
                              fontWeight:
                                  FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),

                          subtitle: Text(
                            _profileExists
                                ? 'Cập nhật họ tên, email '
                                    'liên hệ và SĐT trong '
                                    'hồ sơ cá nhân. '
                                    'Không thay đổi những '
                                    'đơn đã nộp.'

                                : 'Bạn cần tạo hồ sơ '
                                    'tại mục Cá nhân trước '
                                    'khi dùng tùy chọn này.',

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

                      const Divider(),

                      const SizedBox(height: 17),

                      // ==================================
                      // 3. THƯ GIỚI THIỆU
                      // ==================================

                      _sectionTitle(
                        '3. Thư giới thiệu',
                        Icons.edit_note_outlined,
                      ),

                      const SizedBox(height: 13),

                      TextFormField(
                        controller: _letter,
                        maxLines: 4,
                        maxLength: 1000,

                        readOnly: _submitting,

                        decoration:
                            const InputDecoration(
                          hintText:
                              'Xin chào nhà tuyển dụng, '
                              'tôi quan tâm đến vị trí '
                              'này vì...',

                          alignLabelWithHint: true,
                        ),
                      ),

                      // ==================================
                      // LỖI GỬI ĐƠN
                      // ==================================

                      if (_submitError != null) ...[
                        const SizedBox(height: 12),

                        _notice(
                          _submitError!,
                          error: true,
                        ),
                      ],

                      const SizedBox(height: 14),

                      // ==================================
                      // XÁC NHẬN ỨNG TUYỂN
                      // ==================================

                      SizedBox(
                        width: double.infinity,
                        height: 50,

                        child: FilledButton.icon(
                          onPressed: _busy || _cvError != null
                              ? null
                              : _submit,

                          icon: _submitting || _uploadingCv
                              ? const SizedBox(
                                  height: 17,
                                  width: 17,

                                  child:
                                      CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )

                              : const Icon(
                                  Icons.send_rounded,
                                ),

                          label: Text(
                            _submitting
                                ? 'Đang gửi đơn...'

                                : _uploadingCv
                                    ? 'Đang xử lý CV...'

                                    : 'Xác nhận ứng tuyển',
                          ),

                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.blue,
                            foregroundColor: Colors.white,

                            shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(15),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 10),

                      const Center(
                        child: Text(
                          'Hãy kiểm tra lại CV và '
                          'thông tin liên hệ trước khi gửi.',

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
      ),
    );
  }
}
