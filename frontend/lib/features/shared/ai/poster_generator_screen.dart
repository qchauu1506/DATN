import 'package:flutter/material.dart';
import 'dart:typed_data';

import 'poster_api.dart';
import 'poster_download.dart';
import 'poster_template_previews.dart';

class PosterGeneratorScreen extends StatefulWidget {
  const PosterGeneratorScreen({
    super.key,
    required this.token,
    required this.jobDraft,
    this.coverBytes,
  });

  final String token;

  final Map<String, dynamic> jobDraft;

  // Optional original recruitment cover.
  final Uint8List? coverBytes;

  static Future<void> open(
    BuildContext context, {
    required String token,
    required Map<String, dynamic> jobDraft,
    Uint8List? coverBytes,
  }) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PosterGeneratorScreen(
          token: token,
          jobDraft: Map<String, dynamic>.from(jobDraft),
          coverBytes: coverBytes,
        ),
      ),
    );
  }

  @override
  State<PosterGeneratorScreen> createState() => _PosterGeneratorScreenState();
}

class _PosterGeneratorScreenState extends State<PosterGeneratorScreen> {
  // ====================================
  // 1. COLORS
  // ====================================

  static const _primary = Color(0xFF3F78EB);
  static const _navy = Color(0xFF173758);
  static const _muted = Color(0xFF74869D);
  static const _background = Color(0xFFF6F9FE);
  static const _border = Color(0xFFE3EAF4);

  // ====================================
  // 2. STATE
  // ====================================

  late final PosterApi _api;

  late final Map<String, dynamic> _job;

  String _language = 'vi';
  String _style = 'auto';
  String _ratio = '4:5';
  String _layout = 'auto';
  String _imagePlacement = 'auto';
  bool _useImageColors = true;

  bool get _hasSourceImage => widget.coverBytes?.isNotEmpty ?? false;
  bool get _includeImage => _hasSourceImage && _useCoverImage;
  bool get _languageMismatch => _hasContent &&
      _language != 'auto' && _language != _resolvedLanguage;

  String? _resolvedLanguage;
  String? _resolvedStyle;

  String? _primaryColor;
  String? _accentColor;

  bool _generating = false;
  bool _rendering = false;
  bool _downloading = false;

  bool _hasContent = false;
  bool _dirty = false;
  bool _useCoverImage = false;

  String? _error;

  PosterImageResult? _poster;

  bool get _busy => _generating || _rendering || _downloading;

  bool get _canDownloadPoster =>
      !_busy && !_dirty && !_languageMismatch && _poster != null;

  // ====================================
  // 3. CONTROLLERS
  // ====================================

  final _headlineController = TextEditingController();

  final _titleController = TextEditingController();

  final _requirementsController = TextEditingController();

  final _benefitsController = TextEditingController();

  final _locationController = TextEditingController();

  final _ctaController = TextEditingController();
  // Contact is intentionally entered by the recruiter, never by Gemini.
  final _contactEmailController = TextEditingController();

  String _employmentLabel = '';

  List<TextEditingController> get _controllers => [
    _headlineController,
    _titleController,
    _requirementsController,
    _benefitsController,
    _locationController,
    _ctaController,
    _contactEmailController,
  ];

  // ====================================
  // 4. OPTIONS
  // ====================================

  static const _languages = {
    'vi': 'Tiếng Việt',
    'en': 'English',
    'auto': 'Tự động nhận diện',
  };

  static const _styles = {
    'auto': 'Tự động',
    'tech': 'Công nghệ',
    'corporate': 'Doanh nghiệp',
    'hospitality': 'Du lịch – Khách sạn',
    'retail': 'Bán hàng – Dịch vụ',
    'creative': 'Sáng tạo',
  };

  static const _ratios = ['1:1', '4:5', '9:16', '16:9'];

  static const _colors = [
    '#3F78EB',
    '#234B75',
    '#10254B',
    '#285C4A',
    '#A95C35',
    '#B18B45',
    '#7954AB',
    '#E8A66C',
    '#8EC5FF',
    '#FFFFFF',
  ];

  // ====================================
  // 5. LIFECYCLE
  // ====================================

  @override
  void initState() {
    super.initState();

    _api = PosterApi(widget.token);

    _job = Map<String, dynamic>.from(widget.jobDraft);

    _useCoverImage = widget.coverBytes?.isNotEmpty ?? false;
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }

    super.dispose();
  }

  // ====================================
  // 6. HELPERS
  // ====================================

  String _text(dynamic value) {
    return value?.toString().trim() ?? '';
  }

  String _joinLines(dynamic value) {
    if (value is! List) {
      return '';
    }

    return value
        .whereType<String>()
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .join('\n');
  }

  List<String> _readLines(String value) {
    return value
        .split(RegExp(r'\r?\n'))
        .map(
          (line) => line
              .trim()
              .replaceFirst(RegExp(r'^(?:[-•*]\s*|\d+[.)]\s*)'), '')
              .trim(),
        )
        .where((line) => line.isNotEmpty)
        .toList();
  }

  void _markDirty() {
    if (!_hasContent || _dirty) {
      return;
    }

    setState(() {
      _dirty = true;
    });
  }

  String get _effectiveStyle {
    if (_style != 'auto') {
      return _style;
    }

    return _resolvedStyle ?? 'corporate';
  }

  Color _parseColor(String value) {
    return Color(int.parse(value.substring(1), radix: 16) | 0xFF000000);
  }

  // ====================================
  // 7. VALIDATE EDITED CONTENT
  // ====================================

  String? _validateContent() {
    final headline = _headlineController.text.trim();

    final title = _titleController.text.trim();

    final location = _locationController.text.trim();

    final cta = _ctaController.text.trim();
    final email = _contactEmailController.text.trim();

    final requirements = _readLines(_requirementsController.text);

    final benefits = _readLines(_benefitsController.text);

    if (headline.isEmpty || headline.length > 60) {
      return 'Tiêu đề phải có từ '
          '1 đến 60 ký tự.';
    }

    if (title.isEmpty || title.length > 120) {
      return 'Vị trí tuyển dụng phải có '
          'từ 1 đến 120 ký tự.';
    }

    if (location.length > 150) {
      return 'Địa điểm không được '
          'vượt quá 150 ký tự.';
    }

    if (cta.isEmpty || cta.length > 60) {
      return 'Lời kêu gọi ứng tuyển phải '
          'có từ 1 đến 60 ký tự.';
    }

    if (email.isNotEmpty &&
        (email.length > 120 ||
            !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email))) {
      return 'Email nhận CV không hợp lệ.';
    }

    if (requirements.length > 4) {
      return 'Chỉ nên có tối đa '
          '4 yêu cầu tuyển dụng.';
    }

    if (benefits.length > 4) {
      return 'Chỉ nên có tối đa '
          '4 quyền lợi.';
    }

    if ([...requirements, ...benefits].any((item) => item.length > 120)) {
      return 'Mỗi yêu cầu hoặc quyền lợi '
          'không được vượt quá 120 ký tự.';
    }

    return null;
  }

  // ====================================
  // 8. BUILD CONTENT PAYLOAD
  // ====================================

  Map<String, dynamic> _buildContent() {
    return {
      'language': _resolvedLanguage,

      'style': _effectiveStyle,

      'headline': _headlineController.text.trim(),

      'jobTitle': _titleController.text.trim(),

      'requirements': _readLines(_requirementsController.text),

      'benefits': _readLines(_benefitsController.text),

      'location': _locationController.text.trim(),

      'employmentLabel': _employmentLabel,

      'callToAction': _ctaController.text.trim(),
      if (_contactEmailController.text.trim().isNotEmpty)
        'contactEmail': _contactEmailController.text.trim(),
    };
  }

  Map<String, dynamic> _buildDesign() {
    return {
      'style': _effectiveStyle,

      'ratio': _ratio,
      'layout': _layout,
      'imagePlacement': _includeImage ? _imagePlacement : 'none',
      'useImageColors': _includeImage && _useImageColors,

      if (_primaryColor != null) 'primaryColor': _primaryColor,

      if (_accentColor != null) 'accentColor': _accentColor,
    };
  }

  // ====================================
  // 9. CONFIRM REGENERATE
  // ====================================

  Future<bool> _confirmRegenerate() async {
    if (!_hasContent) {
      return true;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Tạo lại nội dung?'),
          content: const Text(
            'Nội dung poster hiện tại sẽ '
            'được thay thế bằng nội dung mới '
            'do AI tạo.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Hủy'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _primary),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Tạo lại'),
            ),
          ],
        );
      },
    );

    return confirmed == true;
  }

  // ====================================
  // 10. GENERATE AI CONTENT
  // ====================================

  Future<void> _generate() async {
    if (_busy) {
      return;
    }

    if (_text(_job['title']).isEmpty) {
      setState(() {
        _error = 'Vui lòng nhập vị trí tuyển dụng.';
      });

      return;
    }

    final confirmed = await _confirmRegenerate();

    if (!mounted || !confirmed || _busy) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _generating = true;
      _error = null;
    });

    var generated = false;

    try {
      final result = await _api.generateContent(
        job: _job,
        language: _language,
        style: _style,
        ratio: _ratio,
      );

      if (!mounted) {
        return;
      }

      final content = Map<String, dynamic>.from(result['content'] as Map);

      final language = _text(content['language']);

      final style = _text(content['style']);

      if (!['vi', 'en'].contains(language) ||
          !_styles.containsKey(style) ||
          style == 'auto') {
        throw const FormatException('Nội dung thiết kế không hợp lệ.');
      }

      setState(() {
        _resolvedLanguage = language;
        _resolvedStyle = style;

        _headlineController.text = _text(content['headline']);

        _titleController.text = _text(content['jobTitle']);

        _requirementsController.text = _joinLines(content['requirements']);

        _benefitsController.text = _joinLines(content['benefits']);

        _locationController.text = _text(content['location']);

        _ctaController.text =
            language == 'vi' ? 'ỨNG TUYỂN NGAY' : 'APPLY NOW';

        _employmentLabel = _text(content['employmentLabel']);

        _hasContent = true;
        _dirty = true;
      });

      generated = true;
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _error = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _generating = false;
        });
      }
    }

    // Tự tạo ảnh sau khi AI sinh nội dung.
    // Không gọi Gemini lần thứ hai.

    if (mounted && generated) {
      await _render();
    }
  }

  // ====================================
  // 11. RENDER PNG
  // ====================================

  Future<void> _render() async {
    if (_busy || !_hasContent) {
      return;
    }

    if (_languageMismatch) {
      setState(() {
        _error = 'Vui lòng tạo lại nội dung để chuyển ngôn ngữ poster.';
      });
      return;
    }
    final validationError = _validateContent();

    if (validationError != null) {
      setState(() {
        _error = validationError;
      });

      return;
    }

    FocusScope.of(context).unfocus();

    final content = _buildContent();
    final design = _buildDesign();

    setState(() {
      _rendering = true;
      _error = null;
    });

    try {
      final result = await _api.renderPoster(
        job: _job,
        content: content,
        design: design,
        coverBytes: _includeImage ? widget.coverBytes : null,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _poster = result;
        _dirty = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _error = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _rendering = false;
        });
      }
    }
  }

  // ====================================
  // DOWNLOAD POSTER
  // ====================================

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }

    final messenger = ScaffoldMessenger.of(context);

    messenger.hideCurrentSnackBar();

    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _downloadPoster() async {
    final poster = _poster;

    if (!_canDownloadPoster || poster == null) {
      return;
    }

    setState(() {
      _downloading = true;
    });

    try {
      final status = await PosterDownload.save(poster);

      if (!mounted) {
        return;
      }

      switch (status) {
        case PosterDownloadStatus.saved:
          _showMessage('Đã lưu ảnh tuyển dụng.');
          break;

        case PosterDownloadStatus.requested:
          _showMessage('Đã gửi yêu cầu tải ảnh xuống.');
          break;

        case PosterDownloadStatus.cancelled:
          // Do not show an error when
          // the user cancels saving.
          break;
      }
    } catch (error) {
      debugPrint('[PosterDownload] ${error.runtimeType}');

      if (!mounted) {
        return;
      }

      _showMessage(
        'Không thể lưu ảnh. '
        'Vui lòng thử lại.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _downloading = false;
        });
      }
    }
  }

  // ====================================
  // 13. SHARED UI
  // ====================================

  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: child,
    );
  }

  Widget _sectionTitle(String title, {String? subtitle}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: _navy,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 5),
          Text(
            subtitle,
            style: const TextStyle(color: _muted, fontSize: 13, height: 1.5),
          ),
        ],
      ],
    );
  }

  Widget _label(String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        value,
        style: const TextStyle(
          color: _navy,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  InputDecoration _decoration({String? hint}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: _muted, fontSize: 13),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: const BorderSide(color: _border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: const BorderSide(color: _border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: const BorderSide(color: _primary, width: 1.5),
      ),
    );
  }

  Widget _dropdown({
    required String label,
    required String value,
    required Map<String, String> items,
    required ValueChanged<String> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(label),
        InputDecorator(
          decoration: _decoration(),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              isDense: true,
              style: const TextStyle(color: _navy, fontSize: 14),
              items: items.entries.map((entry) {
                return DropdownMenuItem(
                  value: entry.key,
                  child: Text(entry.value),
                );
              }).toList(),
              onChanged: _busy
                  ? null
                  : (next) {
                      if (next != null) {
                        onChanged(next);
                      }
                    },
            ),
          ),
        ),
      ],
    );
  }

  Widget _textField({
    required String label,
    required TextEditingController controller,
    int maxLines = 1,
    int? maxLength,
    String? hint,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(label),
        TextField(
          controller: controller,
          enabled: !_busy,
          minLines: maxLines == 1 ? 1 : 3,
          maxLines: maxLines,
          maxLength: maxLength,
          onChanged: (_) => _markDirty(),
          style: const TextStyle(color: _navy, fontSize: 14, height: 1.5),
          decoration: _decoration(hint: hint),
        ),
      ],
    );
  }

  Widget _primaryButton({
    required String label,
    required VoidCallback? onPressed,
    bool loading = false,
  }) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: _primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: _primary.withValues(alpha: 0.45),
          minimumSize: const Size(0, 46),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        ),
        child: loading
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 17,
                    height: 17,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(child: Text(label)),
                ],
              )
            : Text(label),
      ),
    );
  }

  Widget _outlineButton({
    required String label,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: _primary,
          minimumSize: const Size(0, 44),
          side: const BorderSide(color: _border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        ),
        child: Text(label),
      ),
    );
  }

  // ====================================
  // 14. ASPECT RATIO OPTIONS
  // ====================================

  Widget _buildRatios() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label('Tỷ lệ ảnh'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _ratios.map((ratio) {
            final selected = _ratio == ratio;

            return ChoiceChip(
              label: Text(ratio),
              selected: selected,
              showCheckmark: false,
              selectedColor: const Color(0xFFEAF2FF),
              backgroundColor: Colors.white,
              labelStyle: TextStyle(
                color: selected ? _primary : _navy,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
              side: BorderSide(color: selected ? _primary : _border),
              onSelected: _busy
                  ? null
                  : (selected) {
                      if (!selected || _ratio == ratio) {
                        return;
                      }

                      setState(() {
                        _ratio = ratio;

                        if (_hasContent) {
                          _dirty = true;
                        }
                      });
                    },
            );
          }).toList(),
        ),
      ],
    );
  }

  // ====================================
  // 15. COLOR PICKER
  // ====================================

  Widget _buildColorPicker({
    required String label,
    required String? selected,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(label),
        Wrap(
          spacing: 9,
          runSpacing: 9,
          children: [
            ChoiceChip(
              label: const Text('Mặc định'),
              selected: selected == null,
              showCheckmark: false,
              selectedColor: const Color(0xFFEAF2FF),
              side: BorderSide(color: selected == null ? _primary : _border),
              onSelected: _busy ? null : (_) => onChanged(null),
            ),
            ..._colors.map((value) {
              final isSelected = selected == value;

              final color = _parseColor(value);

              return Semantics(
                button: true,
                selected: isSelected,
                label: 'Màu $value',
                child: Tooltip(
                  message: value,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(24),
                    onTap: _busy ? null : () => onChanged(value),
                    child: Container(
                      width: 36,
                      height: 36,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSelected ? _primary : _border,
                          width: isSelected ? 2 : 1,
                        ),
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                        child: isSelected
                            ? Icon(
                                Icons.check,
                                size: 16,
                                color: color.computeLuminance() > 0.5
                                    ? Colors.black
                                    : Colors.white,
                              )
                            : null,
                      ),
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ],
    );
  }

  // ====================================
  // 16. DESIGN SETTINGS
  // ====================================

  static const _layoutLabels = {
    'auto': 'Tự động',
    'full_background': 'Ảnh nổi bật',
    'split': 'Ảnh bên cạnh',
    'curved': 'Khung bo cong',
    'editorial': 'Tạp chí',
    'geometric': 'Năng động',
    'minimal': 'Tối giản',
  };

  void _selectLayout(String value) {
    if (_busy) {
      return;
    }
    setState(() {
      _layout = value;
      _imagePlacement = 'auto';
      if (_hasContent) {
                    _dirty = true;
                  }
    });
  }

  Widget _buildLayoutOptions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label('Bố cục thiết kế'),
        const Text('Chọn mẫu thiết kế. Ảnh minh họa sử dụng nội dung mẫu.',
          style: TextStyle(color: _muted, fontSize: 12)),
        const SizedBox(height: 10),
        ChoiceChip(
          label: const Text('Tự động lựa chọn'),
          selected: _layout == 'auto',
          selectedColor: const Color(0xFFEAF2FF),
          onSelected: _busy ? null : (_) => _selectLayout('auto'),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(builder: (context, constraints) {
          final columns = constraints.maxWidth >= 600 ? 3 : (constraints.maxWidth >= 235 ? 2 : 1);
          final tileWidth = (constraints.maxWidth - (columns - 1) * 8) / columns;
          return Wrap(spacing: 8, runSpacing: 8, children: [
            for (final entry in _layoutLabels.entries.where((e) => e.key != 'auto'))
              SizedBox(width: tileWidth, child: Semantics(
                button: true,
                selected: _layout == entry.key,
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: _busy ? null : () => _selectLayout(entry.key),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _layout == entry.key ? const Color(0xFFEAF2FF) : Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _layout == entry.key ? _primary : _border),
                    ),
                    child: Column(children: [
                      AspectRatio(
                        aspectRatio: 4 / 5,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(5),
                          child: Image.memory(
                            PosterTemplatePreviews.image(entry.key),
                            fit: BoxFit.cover,
                            filterQuality: FilterQuality.medium,
                            gaplessPlayback: true,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(entry.value, textAlign: TextAlign.center,
                        style: const TextStyle(color: _navy, fontSize: 12)),
                    ]),
                  ),
                ),
              )),
          ]);
        }),
        if (!_includeImage && ['full_background', 'split', 'curved'].contains(_layout))
          const Padding(padding: EdgeInsets.only(top: 8), child: Text(
            'Không có ảnh: mẫu vẫn giữ màu và bố cục đồ họa riêng.',
            style: TextStyle(color: _muted, fontSize: 12),
          )),
      ],
    );
  }

  Widget _buildSettings() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(
            'Thiết lập thiết kế',
            subtitle:
                'Lựa chọn ngôn ngữ và '
                'phong cách ảnh tuyển dụng.',
          ),

          const SizedBox(height: 20),

          _dropdown(
            label: 'Ngôn ngữ',
            value: _language,
            items: _languages,
            onChanged: (value) {
              setState(() {
                _language = value;
              });
            },
          ),

          if (_hasContent &&
              _language != 'auto' &&
              _language != _resolvedLanguage) ...[
            const SizedBox(height: 8),
            const Text(
              'Bấm tạo lại nội dung để '
              'chuyển ngôn ngữ poster.',
              style: TextStyle(color: _muted, fontSize: 12),
            ),
          ],

          const SizedBox(height: 16),

          _dropdown(
            label: 'Phong cách',
            value: _style,
            items: _styles,
            onChanged: (value) {
              setState(() {
                _style = value;

                _primaryColor = null;
                _accentColor = null;

                if (_hasContent) {
                  _dirty = true;
                }
              });
            },
          ),

          if (_hasContent && _style == 'auto') ...[
            const SizedBox(height: 7),
            Text(
              'Phong cách AI đề xuất: '
              '${_styles[_effectiveStyle]}',
              style: const TextStyle(color: _muted, fontSize: 12),
            ),
          ],

          const SizedBox(height: 16),

          _buildRatios(),

          const SizedBox(height: 20),
          _buildLayoutOptions(),

          const SizedBox(height: 20),

          _primaryButton(
            label: _generating
                ? 'Đang tạo nội dung...'
                : _hasContent
                ? 'Tạo lại nội dung bằng AI'
                : 'Tạo nội dung bằng AI',
            loading: _generating,
            onPressed: _busy ? null : _generate,
          ),

          if (_hasContent) ...[
            const SizedBox(height: 20),

            const Divider(color: _border),

            const SizedBox(height: 12),

            _buildColorPicker(
              label: 'Màu chủ đạo',
              selected: _primaryColor,
              onChanged: (value) {
                setState(() {
                  _primaryColor = value;
                  _dirty = true;
                });
              },
            ),

            const SizedBox(height: 16),

            _buildColorPicker(
              label: 'Màu nhấn',
              selected: _accentColor,
              onChanged: (value) {
                setState(() {
                  _accentColor = value;
                  _dirty = true;
                });
              },
            ),
          ],
        ],
      ),
    );
  }

  // ====================================
  // 17. CONTENT EDITOR
  // ====================================

  Widget _buildEditor() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(
            'Nội dung poster',
            subtitle:
                'Bạn có thể chỉnh sửa nội dung '
                'trước khi xuất ảnh.',
          ),

          const SizedBox(height: 20),

          _textField(
            label: 'Tiêu đề',
            controller: _headlineController,
            maxLength: 60,
          ),

          const SizedBox(height: 10),

          _textField(
            label: 'Vị trí tuyển dụng',
            controller: _titleController,
            maxLength: 120,
          ),

          const SizedBox(height: 10),

          _textField(
            label: 'Yêu cầu tuyển dụng',
            controller: _requirementsController,
            maxLines: 6,
            hint: 'Mỗi yêu cầu một dòng',
          ),

          const SizedBox(height: 6),

          const Text(
            'Tối đa 4 yêu cầu, '
            '120 ký tự mỗi dòng.',
            style: TextStyle(color: _muted, fontSize: 12),
          ),

          const SizedBox(height: 16),

          _textField(
            label: 'Quyền lợi',
            controller: _benefitsController,
            maxLines: 6,
            hint: 'Mỗi quyền lợi một dòng',
          ),

          const SizedBox(height: 6),

          const Text(
            'Tối đa 4 quyền lợi, '
            '120 ký tự mỗi dòng.',
            style: TextStyle(color: _muted, fontSize: 12),
          ),

          const SizedBox(height: 16),

          _textField(
            label: 'Địa điểm',
            controller: _locationController,
            maxLength: 150,
          ),

          const SizedBox(height: 10),

          _textField(
            label: 'Lời kêu gọi ứng tuyển',
            controller: _ctaController,
            maxLength: 60,
          ),

          const SizedBox(height: 10),

          _label('Email nhận CV (không bắt buộc)'),
          TextField(
            controller: _contactEmailController,
            enabled: !_busy,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            enableSuggestions: false,
            maxLength: 120,
            onChanged: (_) => _markDirty(),
            style: const TextStyle(color: _navy, fontSize: 14),
            decoration: _decoration(hint: 'Email tuyển dụng của doanh nghiệp'),
          ),
          const Text(
            'Email sẽ hiển thị dưới lời kêu gọi ứng tuyển. '
            'Nếu để trống, poster hiển thị “Ứng tuyển qua Salio”.',
            style: TextStyle(color: _muted, fontSize: 12, height: 1.4),
          ),

          const SizedBox(height: 16),

          _primaryButton(
            label: _rendering ? 'Đang tạo ảnh...' : 'Cập nhật ảnh',
            loading: _rendering,
            onPressed: _busy || _languageMismatch ? null : _render,
          ),
        ],
      ),
    );
  }

  // ====================================
  // 18. EMPTY PREVIEW
  // ====================================

  Widget _buildEmptyPreview() {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 320),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: _background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.image_outlined, size: 48, color: _muted),

          const SizedBox(height: 16),

          Text(
            _hasContent ? 'Chưa có ảnh xem trước' : 'Chưa tạo ảnh tuyển dụng',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _navy,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            _hasContent
                ? 'Bấm cập nhật ảnh để '
                      'xem kết quả thiết kế.'
                : 'Lựa chọn thiết kế và tạo '
                      'nội dung bằng AI để bắt đầu.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted, fontSize: 13, height: 1.5),
          ),
        ],
      ),
    );
  }

  // ====================================
  // 19. LOADING PREVIEW
  // ====================================

  Widget _buildLoadingPreview() {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 320),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: _background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: _primary, strokeWidth: 3),

          const SizedBox(height: 20),

          Text(
            _generating ? 'Đang chuẩn bị nội dung' : 'Đang thiết kế ảnh',
            style: const TextStyle(color: _navy, fontWeight: FontWeight.w600),
          ),

          const SizedBox(height: 8),

          const Text(
            'Vui lòng chờ trong giây lát.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _muted, fontSize: 13),
          ),
        ],
      ),
    );
  }

  // ====================================
  // 20. POSTER PREVIEW
  // ====================================

  Widget _buildPreview() {
    final poster = _poster;

    final dimensions = PosterApi.dimensions[_ratio]!;

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(
            'Xem trước ảnh',
            subtitle: poster != null
                ? '${poster.width} × '
                      '${poster.height} px'
                : '${dimensions[0]} × '
                      '${dimensions[1]} px',
          ),

          const SizedBox(height: 18),

          if (_generating || _rendering)
            _buildLoadingPreview()
          else if (poster == null)
            _buildEmptyPreview()
          else
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 580,
                  maxHeight: 650,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.memory(
                    poster.bytes,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (context, error, stack) {
                      return const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('Không thể hiển thị ảnh.'),
                      );
                    },
                  ),
                ),
              ),
            ),

          if ((_dirty || _languageMismatch) && poster != null) ...[
            const SizedBox(height: 12),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7E8),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _languageMismatch
                    ? 'Vui lòng tạo lại nội dung để chuyển ngôn ngữ.'
                    : 'Thiết kế đã thay đổi. Vui lòng cập nhật ảnh trước khi tải xuống.',
                style: const TextStyle(
                  color: Color(0xFF92620D),
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ),
          ],

          const SizedBox(height: 18),

          if (_hasContent)
            _outlineButton(
              label: 'Cập nhật ảnh',
              onPressed: _busy || _languageMismatch ? null : _render,
            ),

          const SizedBox(height: 10),

          // Download poster.
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _canDownloadPoster ? _downloadPoster : null,

              icon: _downloading
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _primary,
                      ),
                    )
                  : const Icon(Icons.download_outlined, size: 19),

              label: Text(_downloading ? 'Đang lưu ảnh...' : 'Tải ảnh xuống'),

              style: OutlinedButton.styleFrom(
                foregroundColor: _primary,
                minimumSize: const Size(0, 44),
                side: const BorderSide(color: _border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
            ),
          ),

          const SizedBox(height: 12),

          const Text(
            'Vui lòng kiểm tra nội dung '
            'trước khi sử dụng ảnh tuyển dụng.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _muted, fontSize: 12, height: 1.5),
          ),
        ],
      ),
    );
  }

  // ====================================
  // 21. ERROR MESSAGE
  // ====================================

  Widget _buildError() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFF4CCCC)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, size: 19, color: Color(0xFFB42318)),

          const SizedBox(width: 10),

          Expanded(
            child: Text(
              _error ?? '',
              style: const TextStyle(
                color: Color(0xFFB42318),
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ),

          IconButton(
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            icon: const Icon(Icons.close, size: 18),
            color: const Color(0xFFB42318),
            onPressed: () {
              setState(() {
                _error = null;
              });
            },
          ),
        ],
      ),
    );
  }

  // ====================================
  // 22. JOB INFORMATION
  // ====================================

  Widget _buildJobInfo() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Tin tuyển dụng',
            style: TextStyle(color: _muted, fontSize: 12),
          ),

          const SizedBox(height: 6),

          Text(
            _text(_job['title']),
            style: const TextStyle(
              color: _navy,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),

          if (_text(_job['location']).isNotEmpty) ...[
            const SizedBox(height: 5),

            Text(
              _text(_job['location']),
              style: const TextStyle(color: _muted, fontSize: 13),
            ),
          ],
        ],
      ),
    );
  }

  // ====================================
  // 23. RESPONSIVE LAYOUT
  // ====================================

  Widget _buildControls() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCoverSource(),

        const SizedBox(height: 16),

        _buildSettings(),

        if (_hasContent) ...[const SizedBox(height: 16), _buildEditor()],
      ],
    );
  }

  Widget _buildLayout() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 900;

        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: desktop ? 24 : 14,
            vertical: 20,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1200),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildJobInfo(),

                  const SizedBox(height: 16),

                  if (_error != null) ...[
                    _buildError(),
                    const SizedBox(height: 16),
                  ],

                  if (desktop)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 5, child: _buildControls()),

                        const SizedBox(width: 20),

                        Expanded(flex: 6, child: _buildPreview()),
                      ],
                    )
                  else ...[
                    _buildControls(),

                    const SizedBox(height: 16),

                    _buildPreview(),
                  ],

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCoverSource() {
    final bytes = widget.coverBytes;

    final hasCover = bytes != null && bytes.isNotEmpty;

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(
            'Ảnh minh họa',
            subtitle: hasCover
                ? 'Ảnh quảng bá từ tin tuyển dụng.'
                : 'Poster sẽ được thiết kế '
                      'không cần ảnh quảng bá.',
          ),

          const SizedBox(height: 16),

          if (bytes != null && bytes.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.memory(
                bytes,
                width: double.infinity,
                height: 180,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stack) {
                  return const Text('Không thể hiển thị ảnh.');
                },
              ),
            ),

            const SizedBox(height: 12),

            SwitchListTile(
              contentPadding: EdgeInsets.zero,

              title: const Text(
                'Sử dụng ảnh quảng bá',
                style: TextStyle(
                  color: _navy,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),

              subtitle: const Text(
                'Kết hợp ảnh với thiết kế poster.',
                style: TextStyle(color: _muted, fontSize: 12),
              ),

              value: _useCoverImage,

              onChanged: _busy
                  ? null
                  : (value) {
                      setState(() {
                        _useCoverImage = value;

                        if (_hasContent) {
                          _dirty = true;
                        }
                      });
                    },
            ),
            if (_includeImage) ...[
              const SizedBox(height: 12),
              _dropdown(
                label: 'Vị trí ảnh',
                value: _imagePlacement,
                items: const {
                  'auto': 'Theo bố cục',
                  'background': 'Ảnh nền toàn khung',
                  'illustration': 'Ảnh minh họa riêng',
                },
                onChanged: (value) => setState(() {
                  _imagePlacement = value;
                  if (value == 'background') {
                    _layout = 'full_background';
                  } else if (value == 'illustration' && _layout == 'full_background') {
                    _layout = 'split';
                  }
                  if (_hasContent) {
                    _dirty = true;
                  }
                }),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Phối màu theo ảnh', style: TextStyle(color: _navy, fontSize: 14)),
                subtitle: const Text('Áp dụng khi chưa chọn màu chủ đạo riêng.', style: TextStyle(color: _muted, fontSize: 12)),
                value: _useImageColors,
                onChanged: _busy ? null : (value) => setState(() {
                  _useImageColors = value;
                  if (_hasContent) {
                    _dirty = true;
                  }
                }),
              ),
            ],
          ] else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: _background,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'Không có ảnh quảng bá. '
                'Hệ thống sẽ sử dụng '
                'đồ họa và màu sắc phù hợp '
                'để thiết kế poster.',
                style: TextStyle(color: _muted, fontSize: 13, height: 1.5),
              ),
            ),
        ],
      ),
    );
  }

  // ====================================
  // 24. MAIN SCREEN
  // ====================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(
          primary: _primary,
          onPrimary: Colors.white,
          secondary: _primary,
        ),
        switchTheme: theme.switchTheme.copyWith(
          thumbColor: WidgetStateProperty.resolveWith((states) =>
              states.contains(WidgetState.selected) ? Colors.white : null),
          trackColor: WidgetStateProperty.resolveWith((states) =>
              states.contains(WidgetState.selected) ? _primary : null),
        ),
      ),
      child: PopScope(
        canPop: !_busy,
        child: Scaffold(
          backgroundColor: _background,
          appBar: AppBar(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            elevation: 0,
            centerTitle: true,
            automaticallyImplyLeading: false,
            title: TextButton.icon(
              onPressed: _busy
                  ? null
                  : () {
                      Navigator.of(context).pop();
                    },
              icon: const Icon(Icons.arrow_back, size: 19),
              label: const Text('Quay lại'),
              style: TextButton.styleFrom(foregroundColor: _navy),
            ),
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(height: 1, color: _border),
            ),
          ),
          body: SafeArea(top: false, child: _buildLayout()),
        ),
      ),
    );
  }
}
