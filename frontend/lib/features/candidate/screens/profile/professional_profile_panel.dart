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

class _ProfessionalProfilePanelState extends State<ProfessionalProfilePanel> {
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

  // ==================== BẢNG MÀU ====================

  static const _navy = Color(0xFF243B53);
  static const _blue = Color(0xFF426B9C);
  static const _iconColor = Color(0xFF3678D4);
  static const _lightBlue = Color(0xFFE5EDF7);
  static const _softBlue = Color(0xFFF0F5FA);
  static const _line = Color(0xFFD6E0EC);
  static const _muted = Color(0xFF64788F);
  static const _green = Color(0xFF248970);
  static const _red = Color(0xFFB85B67);

  static const _captionStyle = TextStyle(
    color: _muted,
    fontSize: 14,
    height: 1.5,
  );

  static const _inputStyle = TextStyle(color: _navy, fontSize: 16, height: 1.5);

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
        content: Text(message, style: const TextStyle(fontSize: 15)),
        backgroundColor: error ? _red : _green,
      ),
    );
  }

  // ==================== TẢI HỒ SƠ ====================

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final response = await _api.getOptional('/api/candidate-profiles/me');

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

  // ==================== ĐỊA ĐIỂM ====================

  void _addLocation([String? suggestion]) {
    final place = (suggestion ?? _newLocation.text).trim();

    if (place.length < 2 || place.length > 100) {
      _notify('Địa điểm phải có từ 2 đến 100 ký tự.', error: true);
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
      _notify('Bạn chỉ có thể chọn tối đa 10 địa điểm.', error: true);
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

  // ==================== LƯU HỒ SƠ ====================

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) {
      return;
    }

    if (_preferredLocations.isEmpty) {
      _notify('Vui lòng thêm ít nhất một địa điểm mong muốn.', error: true);
      return;
    }

    final skills = _skills.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();

    if (skills.length > 30 || skills.any((e) => e.length > 50)) {
      _notify('Tối đa 30 kỹ năng, mỗi kỹ năng tối đa 50 ký tự.', error: true);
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
        await _api.patch('/api/candidate-profiles/me', profile.toJson());
      } else {
        await _api.post('/api/candidate-profiles', profile.toJson());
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

  String? _required(String? value, {int min = 1, int max = 200}) {
    final text = (value ?? '').trim();

    if (text.length < min) {
      return 'Vui lòng nhập ít nhất $min ký tự.';
    }

    if (text.length > max) {
      return 'Tối đa $max ký tự.';
    }

    return null;
  }

  // ==================== STYLE CHUNG ====================

  OutlineInputBorder _inputBorder(Color color) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: color),
    );
  }

  InputDecoration _decoration({
    String? label,
    String? hint,
    bool multiline = false,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      alignLabelWithHint: multiline,
      filled: true,
      fillColor: Colors.white,
      labelStyle: const TextStyle(
        color: _muted,
        fontSize: 15,
        fontWeight: FontWeight.w500,
      ),
      floatingLabelStyle: const TextStyle(
        color: _blue,
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
      hintStyle: const TextStyle(color: Color(0xFF8494A7), fontSize: 15),
      errorStyle: const TextStyle(color: _red, fontSize: 13),
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 16),
      border: _inputBorder(_line),
      enabledBorder: _inputBorder(_line),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: _iconColor, width: 1.5),
      ),
      errorBorder: _inputBorder(_red),
      focusedErrorBorder: _inputBorder(_red),
    );
  }

  ButtonStyle _primaryButton() {
    return FilledButton.styleFrom(
      backgroundColor: _blue,
      foregroundColor: Colors.white,
      elevation: 0,
      minimumSize: const Size(0, 44),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
    );
  }

  ButtonStyle _outlineButton(Color color) {
    return OutlinedButton.styleFrom(
      foregroundColor: color,
      backgroundColor: Colors.white,
      minimumSize: const Size(0, 40),
      side: const BorderSide(color: _line),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
    );
  }

  // ==================== Ô NHẬP LIỆU ====================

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
      cursorColor: _iconColor,
      style: _inputStyle,
      decoration: _decoration(
        label: label,
        hint: hint,
        multiline: maxLines > 1,
      ),
      validator: validator,
    );
  }

  Widget _twoColumns(Widget first, Widget second) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 600) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [first, const SizedBox(height: 16), second],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: first),
            const SizedBox(width: 18),
            Expanded(child: second),
          ],
        );
      },
    );
  }

  // ==================== TIÊU ĐỀ NHÓM ====================

  Widget _section(String title, IconData icon, {String? description}) {
    return Padding(
      padding: const EdgeInsets.only(top: 26, bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 24, color: _iconColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
          if (description != null) ...[
            const SizedBox(height: 8),
            Text(description, style: _captionStyle),
          ],
        ],
      ),
    );
  }

  // ==================== CHỌN ĐỊA ĐIỂM ====================

  Widget _locationOption(String place) {
    final selected = _preferredLocations.any(
      (e) => e.toLowerCase() == place.toLowerCase(),
    );

    return FilterChip(
      label: Text(place),
      selected: selected,
      onSelected: (_) => _toggleLocation(place),
      showCheckmark: true,
      checkmarkColor: const Color(0xFF8070BA),
      backgroundColor: Colors.white,
      selectedColor: const Color(0xFFEFEDF8),
      color: WidgetStateProperty.resolveWith<Color>(
        (states) => states.contains(WidgetState.selected)
            ? const Color(0xFFEFEDF8)
            : Colors.white,
      ),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      pressElevation: 0,
      side: BorderSide(color: selected ? const Color(0xFFD8D2EB) : _line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
      labelStyle: TextStyle(
        color: selected ? const Color(0xFF62577E) : _navy,
        fontSize: 15,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    );
  }

  Widget _selectedLocation(String place) {
    return InputChip(
      label: Text(place),
      onDeleted: () {
        setState(() => _preferredLocations.remove(place));
      },
      backgroundColor: Colors.white,
      deleteIconColor: _iconColor,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      side: const BorderSide(color: _line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
      labelStyle: const TextStyle(
        color: _navy,
        fontSize: 15,
        fontWeight: FontWeight.w500,
      ),
    );
  }

  Widget _locationPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Địa điểm mong muốn',
          style: TextStyle(
            color: _navy,
            fontSize: 16,
            fontWeight: FontWeight.w600,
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
              _locationOption(place),
          ],
        ),

        const SizedBox(height: 14),

        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _newLocation,
                cursorColor: _iconColor,
                style: _inputStyle,
                decoration: _decoration(hint: 'Thêm tỉnh/thành phố khác'),
                onSubmitted: (_) => _addLocation(),
              ),
            ),
            const SizedBox(width: 10),
            IconButton(
              tooltip: 'Thêm địa điểm',
              onPressed: () => _addLocation(),
              style: IconButton.styleFrom(
                backgroundColor: _lightBlue,
                foregroundColor: _iconColor,
                minimumSize: const Size(48, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              icon: const Icon(Icons.add_rounded, size: 24),
            ),
          ],
        ),

        if (_preferredLocations.isNotEmpty) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 7,
            children: [
              for (final place in _preferredLocations) _selectedLocation(place),
            ],
          ),
        ],

        const SizedBox(height: 16),

        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          value: _relocate,
          activeThumbColor: _iconColor,
          activeTrackColor: _lightBlue,
          onChanged: (value) {
            setState(() => _relocate = value);
          },
          title: const Text(
            'Sẵn sàng chuyển nơi ở',
            style: TextStyle(
              color: _navy,
              fontWeight: FontWeight.w600,
              fontSize: 16,
            ),
          ),
          subtitle: const Text(
            'Có thể chuyển đến nơi khác khi nhận việc.',
            style: _captionStyle,
          ),
        ),
      ],
    );
  }

  // ==================== THÊM / SỬA THÔNG TIN ====================

  Future<void> _editRecord({required bool isEducation, int? index}) async {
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
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),

        titlePadding: const EdgeInsets.fromLTRB(22, 22, 16, 0),

        title: Row(
          children: [
            Icon(
              isEducation ? Icons.school_outlined : Icons.work_outline_rounded,
              color: _iconColor,
              size: 26,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                isEducation ? 'Thông tin học vấn' : 'Kinh nghiệm làm việc',
                style: const TextStyle(
                  color: _navy,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Đóng',
              onPressed: () => Navigator.pop(dialogContext),
              icon: const Icon(Icons.close_rounded, color: _muted),
            ),
          ],
        ),

        contentPadding: const EdgeInsets.fromLTRB(22, 20, 22, 10),

        content: SizedBox(
          width: 480,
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
                      cursorColor: _iconColor,
                      style: _inputStyle,
                      decoration: _decoration(
                        label: entry.value,
                        multiline: entry.key == 'description',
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

                        if (['startDate', 'endDate'].contains(entry.key)) {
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
                    const SizedBox(height: 14),
                  ],
                ],
              ),
            ),
          ),
        ),

        actionsPadding: const EdgeInsets.fromLTRB(22, 8, 22, 20),

        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(dialogContext),
            style: _outlineButton(_muted),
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
            style: _primaryButton(),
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

  // ==================== HỌC VẤN / KINH NGHIỆM ====================

  Widget _recordList(bool isEducation) {
    final items = isEducation ? _education : _experience;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < items.length; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _line),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(
                  isEducation
                      ? Icons.school_outlined
                      : Icons.work_outline_rounded,
                  color: _iconColor,
                  size: 26,
                ),

                const SizedBox(width: 14),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isEducation
                            ? _str(items[i]['school'])
                            : _str(items[i]['company']),
                        style: const TextStyle(
                          color: _navy,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        isEducation
                            ? _str(items[i]['degree'])
                            : _str(items[i]['position']),
                        style: const TextStyle(
                          color: _blue,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${_str(items[i]['startDate'])} – '
                        '${_str(items[i]['endDate']).isEmpty ? 'Hiện tại' : _str(items[i]['endDate'])}',
                        style: _captionStyle,
                      ),
                    ],
                  ),
                ),

                IconButton(
                  tooltip: 'Sửa',
                  onPressed: () =>
                      _editRecord(isEducation: isEducation, index: i),
                  icon: const Icon(
                    Icons.edit_outlined,
                    size: 21,
                    color: _iconColor,
                  ),
                ),

                IconButton(
                  tooltip: 'Xóa',
                  onPressed: () {
                    setState(() => items.removeAt(i));
                  },
                  icon: const Icon(Icons.delete_outline, size: 22, color: _red),
                ),
              ],
            ),
          ),

        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () => _editRecord(isEducation: isEducation),
            style: _outlineButton(_blue),
            icon: const Icon(Icons.add_rounded, size: 22, color: _iconColor),
            label: Text(isEducation ? 'Thêm học vấn' : 'Thêm kinh nghiệm'),
          ),
        ),
      ],
    );
  }

  // ==================== GIAO DIỆN CHÍNH ====================

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(50),
        child: Center(child: CircularProgressIndicator(color: _iconColor)),
      );
    }

    if (_error != null) {
      return Column(
        children: [
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _red, fontSize: 15),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: _load,
            style: _outlineButton(_blue),
            child: const Text('Thử lại'),
          ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 650;

        return Container(
          key: const ValueKey('professional'),
          width: double.infinity,
          padding: EdgeInsets.all(wide ? 26 : 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ==================== TIÊU ĐỀ ====================
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: _softBlue,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.assignment_ind_outlined,
                        color: _iconColor,
                        size: 27,
                      ),
                    ),

                    const SizedBox(width: 14),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Hồ sơ cá nhân & nghề nghiệp',
                            style: TextStyle(
                              fontSize: wide ? 25 : 21,
                              fontWeight: FontWeight.w700,
                              color: _navy,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 7),
                          const Text(
                            'Thông tin mặc định sẽ được sử dụng '
                            'để điền sẵn biểu mẫu ứng tuyển.',
                            style: _captionStyle,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                const Divider(height: 1, color: _line),

                // ==================== LIÊN HỆ ====================
                _section('Thông tin liên hệ', Icons.contact_mail_outlined),

                _field(
                  label: 'Họ và tên',
                  controller: _name,
                  validator: (v) => _required(v, min: 2, max: 120),
                ),

                const SizedBox(height: 16),

                _twoColumns(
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
                  _field(
                    label: 'Số điện thoại',
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    validator: (v) {
                      final digits = (v ?? '').replaceAll(
                        RegExp(r'[\s\-\(\)]'),
                        '',
                      );

                      if (!RegExp(r'^\+?[0-9]{9,15}$').hasMatch(digits)) {
                        return 'Số điện thoại chưa hợp lệ.';
                      }

                      return null;
                    },
                  ),
                ),

                const SizedBox(height: 12),

                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.info_outline,
                        size: 19,
                        color: _iconColor,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          'Email đăng nhập: ${widget.email}. '
                          'Sửa email liên hệ không thay đổi '
                          'email đăng nhập.',
                          style: _captionStyle,
                        ),
                      ),
                    ],
                  ),
                ),

                // ==================== ĐỊA ĐIỂM ====================
                _section(
                  'Địa điểm làm việc',
                  Icons.location_on_outlined,
                  description:
                      'Nơi đang ở khác với những nơi bạn '
                      'sẵn sàng làm việc.',
                ),

                _field(
                  label: 'Nơi đang sống',
                  controller: _currentLocation,
                  hint: 'Ví dụ: Đà Nẵng',
                  validator: (v) => _required(v, min: 2, max: 200),
                ),

                const SizedBox(height: 20),

                _locationPicker(),

                // ==================== GIỚI THIỆU ====================
                _section('Giới thiệu bản thân', Icons.person_outline_rounded),

                _twoColumns(
                  _field(
                    label: 'Vị trí nghề nghiệp mong muốn',
                    controller: _headline,
                    hint: 'Ví dụ: Flutter Developer',
                    validator: (v) => _required(v, min: 5, max: 150),
                  ),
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
                ),

                const SizedBox(height: 16),

                _field(
                  label: 'Mô tả bản thân',
                  controller: _about,
                  maxLines: 5,
                  hint:
                      'Giới thiệu năng lực, điểm mạnh, '
                      'mục tiêu nghề nghiệp...',
                  validator: (v) =>
                      (v ?? '').length > 3000 ? 'Tối đa 3000 ký tự.' : null,
                ),

                // ==================== KỸ NĂNG ====================
                _section('Kỹ năng', Icons.auto_awesome_outlined),

                _field(
                  label: 'Nhập các kỹ năng, phân cách bằng dấu phẩy',
                  controller: _skills,
                  maxLines: 2,
                  hint: 'Flutter, Dart, Figma, SQL...',
                ),

                // ==================== HỌC VẤN ====================
                _section('Học vấn', Icons.school_outlined),

                _recordList(true),

                // ==================== KINH NGHIỆM ====================
                _section('Kinh nghiệm làm việc', Icons.work_outline_rounded),

                _recordList(false),

                const SizedBox(height: 28),

                const Divider(height: 1, color: _line),

                const SizedBox(height: 20),

                // ==================== LƯU HỒ SƠ ====================
                Align(
                  alignment: Alignment.centerRight,
                  child: SizedBox(
                    width: wide ? 240 : double.infinity,
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      style: _primaryButton(),
                      icon: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.save_outlined, size: 20),
                      label: Text(
                        _saving ? 'Đang lưu...' : 'Lưu hồ sơ mặc định',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
