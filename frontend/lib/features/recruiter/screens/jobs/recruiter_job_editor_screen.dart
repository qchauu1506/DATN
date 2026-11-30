
import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../auth/data/auth_api.dart';
import '../../data/recruiter_job_model.dart';
import '../../data/recruiter_management_api.dart';

class RecruiterJobEditorScreen extends StatefulWidget {
  final String accessToken;
  final RecruiterJob? job;

  const RecruiterJobEditorScreen({
    super.key,
    required this.accessToken,
    this.job,
  });

  @override
  State<RecruiterJobEditorScreen> createState() =>
      _RecruiterJobEditorScreenState();
}

class _RecruiterJobEditorScreenState
    extends State<RecruiterJobEditorScreen> {
  final _formKey = GlobalKey<FormState>();

  final _title = TextEditingController();
  final _description = TextEditingController();
  final _requirements = TextEditingController();
  final _benefits = TextEditingController();
  final _location = TextEditingController();
  final _salaryMin = TextEditingController();
  final _salaryMax = TextEditingController();
  final _hiringCount = TextEditingController();

  late final RecruiterManagementApi _api;

  List<Map<String, dynamic>> _categories = [];
  String? _categoryId;

  String _workplaceType = 'onsite';
  String _employmentType = 'full_time';
  String _experienceLevel = 'junior';

  bool _salaryNegotiable = false;
  bool _loadingCategories = true;
  bool _saving = false;
  String? _createdDraftId; // Chống tạo nháp trùng khi đăng ngay thất bại.
  bool _createdWithoutId = false;

  DateTime? _deadline;
  String? _error;

  bool get _editing => widget.job != null;

  static const _workplaceOptions = {
    'onsite': 'Tại văn phòng',
    'hybrid': 'Kết hợp',
    'remote': 'Từ xa',
  };

  static const _employmentOptions = {
    'full_time': 'Toàn thời gian',
    'part_time': 'Bán thời gian',
    'contract': 'Hợp đồng',
    'internship': 'Thực tập',
  };

  static const _experienceOptions = {
    'intern': 'Thực tập sinh',
    'fresher': 'Mới ra trường',
    'junior': 'Junior',
    'middle': 'Middle',
    'senior': 'Senior',
  };

  @override
  void initState() {
    super.initState();

    _api = RecruiterManagementApi(
      widget.accessToken,
    );

    final job = widget.job;

    if (job != null) {
      _title.text = job.title;
      _description.text = job.description;
      _requirements.text = job.requirements;
      _benefits.text = job.benefits;
      _location.text = job.location;
      _hiringCount.text = job.hiringCount.toString();

      _salaryMin.text =
          job.salaryMin?.toStringAsFixed(0) ?? '';
      _salaryMax.text =
          job.salaryMax?.toStringAsFixed(0) ?? '';

      _salaryNegotiable = job.salaryNegotiable;

      _workplaceType = job.workplaceType.isEmpty
          ? 'onsite'
          : job.workplaceType;

      _employmentType = job.employmentType.isEmpty
          ? 'full_time'
          : job.employmentType;

      _experienceLevel = job.experienceLevel.isEmpty
          ? 'junior'
          : job.experienceLevel;

      _categoryId = job.categoryId;
      _deadline = job.applicationDeadline;
    } else {
      _hiringCount.text = '1';
      _deadline = DateTime.now().add(
        const Duration(days: 30),
      );
    }

    _loadCategories();
  }

  @override
  void dispose() {
    for (final controller in [
      _title,
      _description,
      _requirements,
      _benefits,
      _location,
      _salaryMin,
      _salaryMax,
      _hiringCount,
    ]) {
      controller.dispose();
    }

    super.dispose();
  }

  String _text(dynamic value) =>
      value?.toString() ?? '';

  Future<void> _loadCategories() async {
    setState(() {
      _loadingCategories = true;
      _error = null;
    });

    try {
      final items = await _api.getCategories();

      if (!mounted) return;

      final ids = items
          .map((e) => _text(e['id'] ?? e['_id']))
          .toSet();

      setState(() {
        _categories = items;

        if (!ids.contains(_categoryId)) {
          _categoryId = null;
        }
      });
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _error = error.message);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = error.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _loadingCategories = false);
      }
    }
  }

  Future<void> _chooseDeadline() async {
    final now = DateTime.now();

    final today = DateTime(
      now.year,
      now.month,
      now.day,
    );

    final initial =
        _deadline != null && !_deadline!.isBefore(today)
            ? _deadline!
            : today.add(const Duration(days: 1));

    final result = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: DateTime(now.year + 5),
      helpText: 'Chọn hạn ứng tuyển',
    );

    if (result == null || !mounted) return;

    setState(() {
      _deadline = DateTime(
        result.year,
        result.month,
        result.day,
        23,
        59,
        59,
      );
    });
  }

  String get _deadlineText {
    final value = _deadline;
    if (value == null) {
      return 'Chọn hạn ứng tuyển';
    }

    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');

    return '$day/$month/${value.year}';
  }

  String? _minLength(String? value, int min) {
    if ((value ?? '').trim().length < min) {
      return 'Cần nhập ít nhất $min ký tự.';
    }
    return null;
  }


  String? _positiveInt(String? value) {
    final result = int.tryParse(
      (value ?? '').trim(),
    );

    if (result == null || result < 1 || result > 1000) {
      return 'Nhập số nguyên từ 1 đến 1000.';
    }

    return null;
  }

  String? _money(String? value) {
    if (_salaryNegotiable) return null;

    final text = (value ?? '').trim();

    if (text.isEmpty) return null;

    final number = int.tryParse(text);

    if (number == null || number < 0) {
      return 'Nhập số nguyên không âm (ví dụ: 12000000).';
    }

    return null;
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    int lines = 1,
    String? hint,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        maxLines: lines,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          alignLabelWithHint: lines > 1,
        ),
        validator: validator,
      ),
    );
  }

  Widget _heading(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 22, 0, 14),
      child: Row(
        children: [
          Icon(icon, color: AppColors.blue),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: AppColors.navy,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dropdown({
    required String title,
    required String value,
    required Map<String, String> options,
    required ValueChanged<String> onChanged,
  }) {
    final values = Map<String, String>.from(options);

    // Hỗ trợ giá trị cũ được lưu từ Backend.
    if (!values.containsKey(value)) {
      values[value] = value;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DropdownButtonFormField<String>(
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: title),
        items: values.entries
            .map(
              (entry) => DropdownMenuItem(
                value: entry.key,
                child: Text(entry.value),
              ),
            )
            .toList(),
        onChanged: (selected) {
          if (selected != null) {
            onChanged(selected);
          }
        },
      ),
    );
  }

  Future<void> _save({required bool publish}) async {
    if (_saving || _loadingCategories ||
        !_formKey.currentState!.validate()) return;

    if (_createdWithoutId) {
      setState(() => _error =
          'Bản nháp đã được tạo nhưng Backend không trả mã tin. '
          'Hãy quay về danh sách để xuất bản, không tạo lại tránh trùng.');
      return;
    }
    if (_categoryId == null) {
      setState(() => _error = 'Vui lòng chọn ngành nghề.');
      return;
    }
    final deadline = _deadline;
    if (deadline == null || !deadline.isAfter(DateTime.now())) {
      setState(() => _error = 'Hạn ứng tuyển phải ở thời điểm tương lai.');
      return;
    }
    final minimum = int.tryParse(_salaryMin.text.trim());
    final maximum = int.tryParse(_salaryMax.text.trim());
    if (!_salaryNegotiable && minimum != null && maximum != null &&
        minimum > maximum) {
      setState(() => _error = 'Lương tối thiểu không được lớn hơn tối đa.');
      return;
    }

    final data = <String, dynamic>{
      'title': _title.text.trim(),
      'categoryId': _categoryId,
      'description': _description.text.trim(),
      'requirements': _requirements.text.trim(),
      'benefits': _benefits.text.trim(),
      'location': _location.text.trim(),
      'workplaceType': _workplaceType,
      'employmentType': _employmentType,
      'experienceLevel': _experienceLevel,
      'salaryNegotiable': _salaryNegotiable,
      'salaryMin': _salaryNegotiable ? null : minimum,
      'salaryMax': _salaryNegotiable ? null : maximum,
      'hiringCount': int.parse(_hiringCount.text.trim()),
      'applicationDeadline': deadline.toUtc().toIso8601String(),
    };

    setState(() { _saving = true; _error = null; });
    try {
      // Lưu theo API hiện tại: POST tạo nháp hoặc PATCH cập nhật.
      String? id = widget.job?.id ?? _createdDraftId;
      if (id == null) {
        id = await _api.createJobAndGetId(data);
        _createdDraftId = id;
        if (id == null) {
          // Backend có thể đã lưu thành công, không tự gửi POST lần nữa.
          _createdWithoutId = true;
          if (!publish) {
            if (mounted) Navigator.of(context).pop(true);
            return;
          }
          throw const ApiException('Bản nháp đã được tạo nhưng Backend '
              'không trả ID. Quay về danh sách để xuất bản, tránh tạo trùng.');
        }
      } else {
        await _api.saveJob(data: data, jobId: id);
      }

      if (publish && widget.job?.status != 'published') {
        // API PATCH /:id/publish hỗ trợ draft và closed sau khi Backend đã sửa.
        await _api.publishJob(id);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error =
          _createdDraftId != null && publish
              ? '${error.message}\nTin đã được lưu. Bạn có thể thử Đăng ngay '
                  'lại hoặc trở về danh sách; sẽ không tạo nháp trùng.'
              : error.message);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: Text(
          _editing
              ? 'Chỉnh sửa tin tuyển dụng'
              : 'Tạo tin tuyển dụng',
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 780,
            ),
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: AppColors.border,
                ),
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Thông tin tin tuyển dụng',
                      style: TextStyle(
                        color: AppColors.navy,
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    const SizedBox(height: 7),

                    const Text(
                      'Nhập đầy đủ thông tin để ứng viên '
                      'hiểu rõ vị trí đang tuyển. '
                      'Bạn có thể lưu nháp hoặc đăng ngay khi thông tin hợp lệ. '
                      'Bản nháp hiện yêu cầu điền đủ các mục bắt buộc.',
                      style: TextStyle(
                        color: AppColors.muted,
                        height: 1.6,
                      ),
                    ),

                    _heading(
                      'Thông tin cơ bản',
                      Icons.work_outline_rounded,
                    ),

                    _field(
                      'Chức danh tuyển dụng',
                      _title,
                      hint: 'Ví dụ: Flutter Developer',
                      validator: (v) => _minLength(v, 5),
                    ),

                    if (_loadingCategories)
                      const Padding(
                        padding: EdgeInsets.all(18),
                        child: Center(
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else
                      DropdownButtonFormField<String>(
                        key: ValueKey(_categoryId),
                        initialValue: _categoryId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Danh mục ngành nghề',
                        ),
                        items: _categories.map((category) {
                          final id = _text(
                            category['id'] ?? category['_id'],
                          );
                          return DropdownMenuItem(
                            value: id,
                            child: Text(
                              _text(category['name']),
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setState(() => _categoryId = value);
                        },
                        validator: (value) =>
                            value == null
                                ? 'Vui lòng chọn ngành nghề.'
                                : null,
                      ),

                    const SizedBox(height: 16),

                    _field(
                      'Địa điểm làm việc',
                      _location,
                      hint: 'Ví dụ: Đà Nẵng',
                      validator: (v) => _minLength(v, 2),
                    ),

                    _dropdown(
                      title: 'Hình thức làm việc',
                      value: _workplaceType,
                      options: _workplaceOptions,
                      onChanged: (value) {
                        setState(() => _workplaceType = value);
                      },
                    ),

                    _dropdown(
                      title: 'Loại công việc',
                      value: _employmentType,
                      options: _employmentOptions,
                      onChanged: (value) {
                        setState(() => _employmentType = value);
                      },
                    ),

                    _dropdown(
                      title: 'Yêu cầu kinh nghiệm',
                      value: _experienceLevel,
                      options: _experienceOptions,
                      onChanged: (value) {
                        setState(() => _experienceLevel = value);
                      },
                    ),

                    _heading(
                      'Nội dung tuyển dụng',
                      Icons.description_outlined,
                    ),

                    _field(
                      'Mô tả công việc',
                      _description,
                      lines: 6,
                      validator: (v) => _minLength(v, 20),
                    ),

                    _field(
                      'Yêu cầu ứng viên',
                      _requirements,
                      lines: 5,
                      validator: (v) => _minLength(v, 10),
                    ),

                    _field(
                      'Quyền lợi',
                      _benefits,
                      lines: 4,
                    ),

                    _heading(
                      'Lương và số lượng tuyển',
                      Icons.payments_outlined,
                    ),

                    SwitchListTile.adaptive(
                      title: const Text(
                        'Mức lương thỏa thuận',
                      ),
                      subtitle: const Text(
                        'Không hiển thị khoảng lương cố định.',
                      ),
                      value: _salaryNegotiable,
                      contentPadding: EdgeInsets.zero,
                      onChanged: (value) {
                        setState(() {
                          _salaryNegotiable = value;
                        });
                      },
                    ),

                    if (!_salaryNegotiable) ...[
                      _field(
                        'Mức lương tối thiểu',
                        _salaryMin,
                        keyboardType:
                            TextInputType.number,
                        hint: 'Ví dụ: 12000000',
                        validator: _money,
                      ),
                      _field(
                        'Mức lương tối đa',
                        _salaryMax,
                        keyboardType:
                            TextInputType.number,
                        validator: _money,
                      ),
                    ],

                    _field(
                      'Số lượng cần tuyển',
                      _hiringCount,
                      keyboardType: TextInputType.number,
                      validator: _positiveInt,
                    ),

                    _heading(
                      'Thời hạn tuyển dụng',
                      Icons.event_outlined,
                    ),

                    OutlinedButton.icon(
                      onPressed: _chooseDeadline,
                      icon: const Icon(
                        Icons.calendar_month_outlined,
                      ),
                      label: Text(
                        'Hạn ứng tuyển: $_deadlineText',
                      ),
                    ),

                    if (_error != null) ...[
                      const SizedBox(height: 22),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFEFF1),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Text(
                          _error!,
                          style: const TextStyle(
                            color: Color(0xFFB65261),
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 29),

                    LayoutBuilder(
                      builder: (context, constraints) {
                        final editingPublished = widget.job?.status == 'published';
                        final editingClosed = widget.job?.status == 'closed';
                        final saveLabel = _editing && editingPublished
                            ? 'Lưu thay đổi'
                            : _editing && editingClosed
                                ? 'Lưu thay đổi'
                                : 'Lưu nháp';
                        final publishLabel = editingClosed
                            ? 'Đăng lại'
                            : _editing ? 'Xuất bản' : 'Đăng ngay';
                        final saveButton = OutlinedButton.icon(
                          onPressed: _saving ? null : () => _save(publish: false),
                          icon: const Icon(Icons.save_outlined),
                          label: Text(_saving ? 'Đang xử lý...' : saveLabel),
                        );
                        final publishButton = FilledButton.icon(
                          onPressed: _saving ? null : () => _save(publish: true),
                          icon: const Icon(Icons.publish_rounded),
                          label: Text(_saving ? 'Đang xử lý...' : publishLabel),
                        );
                        if (editingPublished) {
                          return SizedBox(width: double.infinity, height: 50,
                              child: saveButton);
                        }
                        if (constraints.maxWidth < 460) {
                          return Column(children: [
                            SizedBox(width: double.infinity, height: 50, child: saveButton),
                            const SizedBox(height: 10),
                            SizedBox(width: double.infinity, height: 50, child: publishButton),
                          ]);
                        }
                        return Row(children: [
                          Expanded(child: SizedBox(height: 50, child: saveButton)),
                          const SizedBox(width: 12),
                          Expanded(child: SizedBox(height: 50, child: publishButton)),
                        ]);
                      },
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
