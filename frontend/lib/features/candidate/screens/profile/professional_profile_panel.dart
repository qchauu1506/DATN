
import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../data/candidate_api.dart';
import '../../data/candidate_profile_data.dart';

class ProfessionalProfilePanel extends StatefulWidget {
  final String accessToken;
  final String fullName;
  final String email;

  const ProfessionalProfilePanel({
    super.key,
    required this.accessToken,
    required this.fullName,
    required this.email,
  });

  @override
  State<ProfessionalProfilePanel> createState() =>
      _ProfessionalProfilePanelState();
}

class _ProfessionalProfilePanelState
    extends State<ProfessionalProfilePanel> {
  final _formKey = GlobalKey<FormState>();

  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _currentLocation = TextEditingController();
  final _newLocation = TextEditingController();
  final _headline = TextEditingController();
  final _about = TextEditingController();
  final _portfolio = TextEditingController();
  final _skills = TextEditingController();

  late final CandidateApi _api;

  final List<String> _preferredLocations = [];
  List<Map<String, dynamic>> _education = [];
  List<Map<String, dynamic>> _experience = [];

  bool _relocate = false;
  bool _exists = false;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _api = CandidateApi(widget.accessToken);
    _load();
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _email,
      _phone,
      _currentLocation,
      _newLocation,
      _headline,
      _about,
      _portfolio,
      _skills,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String _str(dynamic value) => value?.toString() ?? '';

  void _notify(String message, {bool error = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error
            ? const Color(0xFFB85B67)
            : const Color(0xFF248970),
      ),
    );
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final response = await _api.getOptional(
        '/api/candidate-profiles/me',
      );

      final profile = CandidateProfileData.fromApi(
        response,
        fallbackName: widget.fullName,
        fallbackEmail: widget.email,
      );

      if (!mounted) return;

      setState(() {
        _exists = response != null;

        _name.text = profile.fullName;
        _email.text = profile.contactEmail;
        _phone.text = profile.phone;
        _currentLocation.text = profile.currentLocation;
        _headline.text = profile.headline;
        _about.text = profile.about;
        _portfolio.text = profile.portfolioUrl;
        _skills.text = profile.skills.join(', ');

        _relocate = profile.willingToRelocate;

        _preferredLocations
          ..clear()
          ..addAll(profile.preferredLocations);

        _education = profile.education;
        _experience = profile.experience;
      });
    } catch (error) {
      if (mounted) {
        setState(() => _error = error.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void _addLocation([String? suggestion]) {
    final place = (suggestion ?? _newLocation.text).trim();

    if (place.length < 2 || place.length > 100) {
      _notify(
        'Địa điểm phải có từ 2 đến 100 ký tự.',
        error: true,
      );
      return;
    }

    final exists = _preferredLocations.any(
      (e) => e.toLowerCase() == place.toLowerCase(),
    );

    if (exists) {
      _newLocation.clear();
      return;
    }

    if (_preferredLocations.length >= 10) {
      _notify(
        'Bạn chỉ có thể chọn tối đa 10 địa điểm.',
        error: true,
      );
      return;
    }

    setState(() => _preferredLocations.add(place));
    _newLocation.clear();
  }

  void _toggleLocation(String place) {
    final index = _preferredLocations.indexWhere(
      (e) => e.toLowerCase() == place.toLowerCase(),
    );

    if (index >= 0) {
      setState(() => _preferredLocations.removeAt(index));
    } else {
      _addLocation(place);
    }
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) {
      return;
    }

    if (_preferredLocations.isEmpty) {
      _notify(
        'Vui lòng thêm ít nhất một địa điểm mong muốn.',
        error: true,
      );
      return;
    }

    final skills = _skills.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();

    if (skills.length > 30 ||
        skills.any((e) => e.length > 50)) {
      _notify(
        'Tối đa 30 kỹ năng, mỗi kỹ năng tối đa 50 ký tự.',
        error: true,
      );
      return;
    }

    final profile = CandidateProfileData(
      fullName: _name.text,
      contactEmail: _email.text,
      phone: _phone.text,
      currentLocation: _currentLocation.text,
      preferredLocations: List.of(_preferredLocations),
      willingToRelocate: _relocate,
      headline: _headline.text,
      about: _about.text,
      portfolioUrl: _portfolio.text,
      skills: skills,
      education: _education,
      experience: _experience,
    );

    setState(() => _saving = true);

    try {
      if (_exists) {
        await _api.patch(
          '/api/candidate-profiles/me',
          profile.toJson(),
        );
      } else {
        await _api.post(
          '/api/candidate-profiles',
          profile.toJson(),
        );
      }

      if (!mounted) return;
      _notify('Đã lưu hồ sơ cá nhân và nghề nghiệp!');
      await _load();
    } catch (error) {
      _notify(error.toString(), error: true);
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  String? _required(
    String? value, {
    int min = 1,
    int max = 200,
  }) {
    final text = (value ?? '').trim();
    if (text.length < min) {
      return 'Vui lòng nhập ít nhất $min ký tự.';
    }
    if (text.length > max) {
      return 'Tối đa $max ký tự.';
    }
    return null;
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    int maxLines = 1,
    String? hint,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        alignLabelWithHint: maxLines > 1,
      ),
      validator: validator,
    );
  }

  Widget _section(
    String title,
    IconData icon, {
    String? description,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 27, bottom: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.blue),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          if (description != null) ...[
            const SizedBox(height: 6),
            Text(
              description,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ===========================================
  // THÊM VÀ CHỈNH SỬA HỌC VẤN / KINH NGHIỆM
  // ===========================================

  Future<void> _editRecord({
    required bool isEducation,
    int? index,
  }) async {
    final items = isEducation ? _education : _experience;

    final old = index == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(items[index]);

    final fields = isEducation
        ? <String, String>{
            'school': 'Tên trường',
            'degree': 'Bằng cấp',
            'major': 'Chuyên ngành',
            'startDate': 'Bắt đầu (YYYY-MM)',
            'endDate': 'Kết thúc (YYYY-MM, nếu có)',
          }
        : <String, String>{
            'company': 'Công ty',
            'position': 'Vị trí công việc',
            'startDate': 'Bắt đầu (YYYY-MM)',
            'endDate': 'Kết thúc (YYYY-MM, nếu có)',
            'description': 'Mô tả công việc',
          };

    final controllers = {
      for (final key in fields.keys)
        key: TextEditingController(text: _str(old[key])),
    };

    final formKey = GlobalKey<FormState>();

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          isEducation ? 'Thông tin học vấn' : 'Kinh nghiệm làm việc',
        ),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final entry in fields.entries) ...[
                    TextFormField(
                      controller: controllers[entry.key],
                      maxLines: entry.key == 'description' ? 3 : 1,
                      decoration: InputDecoration(
                        labelText: entry.value,
                      ),
                      validator: (value) {
                        final text = (value ?? '').trim();
                        final optional = [
                          'major',
                          'endDate',
                          'description',
                        ].contains(entry.key);

                        if (!optional && text.isEmpty) {
                          return 'Vui lòng nhập thông tin.';
                        }

                        if ([
                          'startDate',
                          'endDate',
                        ].contains(entry.key)) {
                          if (text.isNotEmpty &&
                              !RegExp(
                                r'^\d{4}-(0[1-9]|1[0-2])$',
                              ).hasMatch(text)) {
                            return 'Định dạng phải là YYYY-MM.';
                          }
                        }

                        if (entry.key == 'endDate' &&
                            text.isNotEmpty &&
                            text.compareTo(
                              controllers['startDate']!.text.trim(),
                            ) <
                                0) {
                          return 'Ngày kết thúc không hợp lệ.';
                        }

                        if (text.length > 2000) {
                          return 'Nội dung quá dài.';
                        }

                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;

              final changed = Map<String, dynamic>.from(old);

              for (final entry in controllers.entries) {
                final value = entry.value.text.trim();

                if (value.isEmpty) {
                  changed.remove(entry.key);
                } else {
                  changed[entry.key] = value;
                }
              }

              Navigator.pop(dialogContext, changed);
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );

    for (final controller in controllers.values) {
      controller.dispose();
    }

    if (!mounted || result == null) return;

    setState(() {
      if (index == null) {
        items.add(result);
      } else {
        items[index] = result;
      }
    });
  }

  Widget _recordList(bool isEducation) {
    final items = isEducation ? _education : _experience;

    return Column(
      children: [
        for (int i = 0; i < items.length; i++) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 9),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F9FF),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Icon(
                  isEducation
                      ? Icons.school_outlined
                      : Icons.work_outline_rounded,
                  color: AppColors.blue,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isEducation
                            ? _str(items[i]['school'])
                            : _str(items[i]['company']),
                        style: const TextStyle(
                          color: AppColors.navy,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        isEducation
                            ? _str(items[i]['degree'])
                            : _str(items[i]['position']),
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        '${_str(items[i]['startDate'])} – '
                        '${_str(items[i]['endDate']).isEmpty ? 'Hiện tại' : _str(items[i]['endDate'])}',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Sửa',
                  onPressed: () => _editRecord(
                    isEducation: isEducation,
                    index: i,
                  ),
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: 'Xóa',
                  onPressed: () {
                    setState(() => items.removeAt(i));
                  },
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Color(0xFFB85B67),
                  ),
                ),
              ],
            ),
          ),
        ],
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () => _editRecord(
              isEducation: isEducation,
            ),
            icon: const Icon(Icons.add_rounded),
            label: Text(
              isEducation ? 'Thêm học vấn' : 'Thêm kinh nghiệm',
            ),
          ),
        ),
      ],
    );
  }

  // ===========================================
  // GIAO DIỆN CHÍNH
  // ===========================================

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(50),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null) {
      return Column(
        children: [
          Text(_error!, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: _load,
            child: const Text('Thử lại'),
          ),
        ],
      );
    }

    return Container(
      key: const ValueKey('professional'),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: AppColors.border),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Hồ sơ cá nhân & nghề nghiệp',
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w800,
                color: AppColors.navy,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Thông tin mặc định sẽ được sử dụng '
              'để điền sẵn biểu mẫu ứng tuyển.',
              style: TextStyle(
                color: AppColors.muted,
                height: 1.6,
              ),
            ),

            _section(
              'Thông tin liên hệ',
              Icons.contact_mail_outlined,
            ),

            _field(
              label: 'Họ và tên',
              controller: _name,
              validator: (v) => _required(v, min: 2, max: 120),
            ),
            const SizedBox(height: 14),
            _field(
              label: 'Email liên hệ',
              controller: _email,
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
            const SizedBox(height: 14),
            _field(
              label: 'Số điện thoại',
              controller: _phone,
              keyboardType: TextInputType.phone,
              validator: (v) {
                final digits = (v ?? '').replaceAll(
                  RegExp(r'[\s\-\(\)]'),
                  '',
                );
                if (!RegExp(r'^\+?[0-9]{9,15}$')
                    .hasMatch(digits)) {
                  return 'Số điện thoại chưa hợp lệ.';
                }
                return null;
              },
            ),

            const SizedBox(height: 9),
            Text(
              'Email đăng nhập: ${widget.email}. '
              'Sửa email liên hệ không thay đổi email đăng nhập.',
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 12,
                height: 1.5,
              ),
            ),

            _section(
              'Địa điểm làm việc',
              Icons.location_on_outlined,
              description:
                  'Nơi đang ở khác với những nơi bạn sẵn sàng làm việc.',
            ),

            _field(
              label: 'Nơi đang sống',
              controller: _currentLocation,
              hint: 'Ví dụ: Đà Nẵng',
              validator: (v) => _required(v, min: 2, max: 200),
            ),

            const SizedBox(height: 20),

            const Text(
              'Địa điểm mong muốn',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: AppColors.navy,
              ),
            ),
            const SizedBox(height: 10),

            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final place in [
                  'Đà Nẵng',
                  'TP.HCM',
                  'Hà Nội',
                  'Làm việc từ xa',
                ])
                  FilterChip(
                    label: Text(place),
                    selected: _preferredLocations.any(
                      (e) =>
                          e.toLowerCase() ==
                          place.toLowerCase(),
                    ),
                    onSelected: (_) => _toggleLocation(place),
                  ),
              ],
            ),

            const SizedBox(height: 13),

            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _newLocation,
                    decoration: const InputDecoration(
                      hintText: 'Thêm tỉnh/thành phố khác',
                      isDense: true,
                    ),
                    onSubmitted: (_) => _addLocation(),
                  ),
                ),
                const SizedBox(width: 9),
                IconButton.filledTonal(
                  tooltip: 'Thêm địa điểm',
                  onPressed: () => _addLocation(),
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),

            if (_preferredLocations.isNotEmpty) ...[
              const SizedBox(height: 15),
              Wrap(
                spacing: 8,
                runSpacing: 7,
                children: [
                  for (final place in _preferredLocations)
                    InputChip(
                      label: Text(place),
                      onDeleted: () {
                        setState(
                          () => _preferredLocations.remove(place),
                        );
                      },
                    ),
                ],
              ),
            ],

            const SizedBox(height: 15),

            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _relocate,
              onChanged: (value) {
                setState(() => _relocate = value);
              },
              title: const Text(
                'Sẵn sàng chuyển nơi ở',
                style: TextStyle(
                  color: AppColors.navy,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: const Text(
                'Có thể chuyển đến nơi khác khi nhận việc.',
                style: TextStyle(color: AppColors.muted),
              ),
            ),

            _section(
              'Giới thiệu bản thân',
              Icons.person_outline_rounded,
            ),

            _field(
              label: 'Vị trí nghề nghiệp mong muốn',
              controller: _headline,
              hint: 'Ví dụ: Flutter Developer',
              validator: (v) => _required(v, min: 5, max: 150),
            ),

            const SizedBox(height: 15),

            _field(
              label: 'Mô tả bản thân',
              controller: _about,
              maxLines: 5,
              hint:
                  'Giới thiệu năng lực, điểm mạnh, mục tiêu nghề nghiệp...',
              validator: (v) =>
                  (v ?? '').length > 3000
                      ? 'Tối đa 3000 ký tự.'
                      : null,
            ),

            const SizedBox(height: 15),

            _field(
              label: 'Portfolio (URL)',
              controller: _portfolio,
              hint: 'https://portfolio.example.com',
              keyboardType: TextInputType.url,
              validator: (v) {
                final text = (v ?? '').trim();
                if (text.isEmpty) return null;

                final uri = Uri.tryParse(text);
                if (uri == null ||
                    !uri.hasAuthority ||
                    !['http', 'https'].contains(uri.scheme)) {
                  return 'Vui lòng nhập URL hợp lệ.';
                }
                return null;
              },
            ),

            _section(
              'Kỹ năng',
              Icons.auto_awesome_outlined,
            ),

            _field(
              label: 'Nhập các kỹ năng, phân cách bằng dấu phẩy',
              controller: _skills,
              maxLines: 2,
              hint: 'Flutter, Dart, Figma, SQL...',
            ),

            _section(
              'Học vấn',
              Icons.school_outlined,
            ),
            _recordList(true),

            _section(
              'Kinh nghiệm làm việc',
              Icons.work_outline_rounded,
            ),
            _recordList(false),

            const SizedBox(height: 30),

            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(
                  _saving
                      ? 'Đang lưu...'
                      : 'Lưu hồ sơ mặc định',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
