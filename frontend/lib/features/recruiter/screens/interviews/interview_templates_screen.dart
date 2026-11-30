import 'package:flutter/material.dart';

import '../../data/interview_template_api.dart';

// ============================================================
// CÁC THÔNG TIN TỰ ĐỘNG: NGƯỜI DÙNG NHÌN THẤY TÊN TIẾNG VIỆT,
// BACKEND VẪN NHẬN ĐÚNG {{variable}} NHƯ TRƯỚC.
// ============================================================
class _TemplateField {
  final String key;
  final String label;
  final String example;
  final IconData icon;

  const _TemplateField(this.key, this.label, this.example, this.icon);

  String get friendly => '[$label]';
  String get stored => '{{$key}}';
}

const _availableFields = <_TemplateField>[
  _TemplateField(
    'candidateName', 'Tên ứng viên', 'Nguyễn Minh Anh', Icons.person_outline,
  ),
  _TemplateField(
    'companyName', 'Tên công ty', 'Công ty Ánh Dương', Icons.apartment,
  ),
  _TemplateField(
    'jobTitle', 'Vị trí tuyển dụng', 'Lập trình viên Flutter', Icons.work_outline,
  ),
  _TemplateField(
    'interviewDate', 'Ngày phỏng vấn', '05/12/2026', Icons.calendar_today_outlined,
  ),
  _TemplateField(
    'interviewTime', 'Giờ phỏng vấn', '09:00', Icons.access_time,
  ),
  _TemplateField(
    'interviewMode', 'Hình thức phỏng vấn', 'Trực tuyến', Icons.video_call_outlined,
  ),
  _TemplateField(
    'interviewLocation', 'Link hoặc địa điểm',
    'https://meet.google.com/abc-defg-hij', Icons.location_on_outlined,
  ),
  _TemplateField(
    'duration', 'Thời lượng', '60 phút', Icons.timer_outlined,
  ),
  _TemplateField(
    'note', 'Ghi chú', 'Vui lòng chuẩn bị CV và đến đúng giờ',
    Icons.notes_outlined,
  ),
];

// Hiện [Tên ứng viên] thay vì {{candidateName}}.
String _toFriendly(String value) {
  var output = value;
  for (final field in _availableFields) {
    output = output.replaceAll(
      RegExp(r'\{\{\s*' + RegExp.escape(field.key) + r'\s*\}\}'),
      field.friendly,
    );
  }
  return output;
}

// Chỉ dùng trước khi gọi API lưu mẫu.
String _toStored(String value) {
  var output = value;
  for (final field in _availableFields) {
    output = output.replaceAll(field.friendly, field.stored);
  }
  return output;
}

// Dữ liệu giả chỉ dành cho XEM TRƯỚC mẫu, không được gửi đi.
String _demoPreview(String value) {
  var output = value;
  for (final field in _availableFields) {
    output = output.replaceAll(field.friendly, field.example);
    output = output.replaceAll(field.stored, field.example);
  }
  return output;
}

const _sampleSubject = 'Thư mời phỏng vấn – [Vị trí tuyển dụng]';
const _sampleBody = 'Kính gửi [Tên ứng viên],\n\n'
    'Công ty [Tên công ty] trân trọng mời bạn tham gia buổi phỏng vấn '
    'cho vị trí [Vị trí tuyển dụng].\n\n'
    'Thời gian: [Giờ phỏng vấn], ngày [Ngày phỏng vấn].\n'
    'Hình thức: [Hình thức phỏng vấn].\n'
    'Địa điểm/Link phòng họp: [Link hoặc địa điểm].\n'
    'Thời lượng: [Thời lượng].\n'
    'Ghi chú: [Ghi chú].\n\n'
    'Vui lòng xác nhận tham gia hoặc đề xuất đổi lịch trên Salio.\n\n'
    'Trân trọng,\nBộ phận Tuyển dụng – [Tên công ty]';

// ============================================================
// DANH SÁCH MẪU THƯ CỦA CÔNG TY
// ============================================================
class InterviewTemplatesScreen extends StatefulWidget {
  final String accessToken;

  const InterviewTemplatesScreen({
    super.key,
    required this.accessToken,
  });

  @override
  State<InterviewTemplatesScreen> createState() =>
      _InterviewTemplatesScreenState();
}

class _InterviewTemplatesScreenState extends State<InterviewTemplatesScreen> {
  static const _blue = Color(0xFF4588DC);
  static const _navy = Color(0xFF203653);
  static const _muted = Color(0xFF718096);
  static const _border = Color(0xFFE1EAF4);

  late final InterviewTemplateApi _api;
  List<InterviewLetterTemplate> _items = [];
  bool _loading = true;
  String? _error;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _api = InterviewTemplateApi(widget.accessToken);
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await _api.getTemplates();
      if (mounted) setState(() => _items = items);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _message(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error
            ? const Color(0xFFC15C69)
            : const Color(0xFF288F75),
      ),
    );
  }

  Future<void> _openEditor({
    InterviewLetterTemplate? existing,
    bool useExample = false,
  }) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _TemplateEditorDialog(
        api: _api,
        existing: existing,
        useExample: useExample,
      ),
    );
    if (saved == true && mounted) {
      _message(existing == null ? 'Đã tạo mẫu thư.' : 'Đã cập nhật mẫu thư.');
      await _load();
    }
  }

  Future<void> _setDefault(InterviewLetterTemplate item) async {
    if (_busyId != null) return;
    setState(() => _busyId = item.id);
    try {
      await _api.setDefault(item.id);
      _message('Đã đặt "${item.name}" làm mẫu mặc định.');
      await _load();
    } catch (error) {
      _message(error.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _delete(InterviewLetterTemplate item) async {
    if (_busyId != null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa mẫu thư?'),
        content: Text(
          'Xóa "${item.name}"? Các thư mời đã gửi cho ứng viên '
          'vẫn được giữ nguyên.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Xóa mẫu'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busyId = item.id);
    try {
      await _api.deleteTemplate(item.id);
      _message('Đã xóa mẫu thư.');
      await _load();
    } catch (error) {
      _message(error.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Widget _templateCard(InterviewLetterTemplate item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 13),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.mark_email_read_outlined, color: _blue),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  item.name,
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (item.isDefault)
                const Chip(
                  label: Text('Mẫu mặc định'),
                  backgroundColor: Color(0xFFE9F3FF),
                  side: BorderSide.none,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            _toFriendly(item.subject),
            style: const TextStyle(
              color: _navy,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _toFriendly(item.body),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _muted, height: 1.5),
          ),
          const SizedBox(height: 15),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _busyId != null
                    ? null
                    : () => _openEditor(existing: item),
                icon: const Icon(Icons.edit_outlined, size: 17),
                label: const Text('Chỉnh sửa / Xem trước'),
              ),
              if (!item.isDefault)
                OutlinedButton.icon(
                  onPressed: _busyId != null ? null : () => _setDefault(item),
                  icon: const Icon(Icons.star_border, size: 17),
                  label: const Text('Đặt mặc định'),
                ),
              TextButton.icon(
                onPressed: _busyId != null ? null : () => _delete(item),
                icon: const Icon(Icons.delete_outline, size: 17),
                label: const Text('Xóa'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F8FC),
      appBar: AppBar(
        title: const Text('Mẫu thư mời phỏng vấn'),
        backgroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Làm mới danh sách',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFE8F2FF), Color(0xFFF5FAFF)],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _border),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mẫu thư của công ty',
                      style: TextStyle(
                        color: _navy,
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 9),
                    Text(
                      'Soạn thư như văn bản thông thường. Khi cần tên ứng viên, '
                      'ngày phỏng vấn hay link họp, chỉ cần bấm '
                      '“Chèn thông tin”. Salio sẽ tự điền khi gửi.',
                      style: TextStyle(color: _muted, height: 1.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: _loading || _items.length >= 30
                        ? null
                        : () => _openEditor(),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Tạo mẫu mới'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _loading || _items.length >= 30
                        ? null
                        : () => _openEditor(useExample: true),
                    icon: const Icon(Icons.auto_awesome_outlined),
                    label: const Text('Tạo từ mẫu gợi ý'),
                  ),
                  Text(
                    '${_items.length}/30 mẫu',
                    style: const TextStyle(color: _muted),
                  ),
                ],
              ),
              const SizedBox(height: 19),
              if (_loading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_error != null)
                Column(
                  children: [
                    Text(
                      _error!,
                      style: const TextStyle(color: Color(0xFFBD5868)),
                    ),
                    const SizedBox(height: 8),
                    TextButton(onPressed: _load, child: const Text('Thử lại')),
                  ],
                )
              else if (_items.isEmpty)
                Container(
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _border),
                  ),
                  child: const Column(
                    children: [
                      Icon(Icons.mail_outline_rounded, color: _blue, size: 42),
                      SizedBox(height: 12),
                      Text(
                        'Công ty chưa có mẫu thư nào',
                        style: TextStyle(
                          color: _navy,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 7),
                      Text(
                        'Nhấn “Tạo mẫu mới” để tự viết hoặc “Tạo từ mẫu gợi ý” '
                        'để có sẵn một nội dung tham khảo.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: _muted, height: 1.5),
                      ),
                    ],
                  ),
                )
              else
                for (final item in _items) _templateCard(item),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// TRÌNH SOẠN MẪU THƯ: SOẠN THẢO / XEM TRƯỚC
// ============================================================
class _TemplateEditorDialog extends StatefulWidget {
  final InterviewTemplateApi api;
  final InterviewLetterTemplate? existing;
  final bool useExample;

  const _TemplateEditorDialog({
    required this.api,
    this.existing,
    this.useExample = false,
  });

  @override
  State<_TemplateEditorDialog> createState() => _TemplateEditorDialogState();
}

class _TemplateEditorDialogState extends State<_TemplateEditorDialog> {
  static const _blue = Color(0xFF4588DC);
  static const _navy = Color(0xFF203653);
  static const _muted = Color(0xFF718096);
  static const _border = Color(0xFFE1EAF4);

  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _subject = TextEditingController();
  final _body = TextEditingController();
  bool _makeDefault = false;
  bool _saving = false;
  bool _preview = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _name.text = existing?.name ?? (widget.useExample ? 'Thư mời phỏng vấn tiêu chuẩn' : '');
    _subject.text = existing != null
        ? _toFriendly(existing.subject)
        : (widget.useExample ? _sampleSubject : '');
    _body.text = existing != null
        ? _toFriendly(existing.body)
        : (widget.useExample ? _sampleBody : '');
    _makeDefault = existing?.isDefault ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  String? _required(String? value) {
    return (value ?? '').trim().isEmpty ? 'Vui lòng nhập thông tin.' : null;
  }

  void _insertToken(TextEditingController controller, _TemplateField field) {
    final text = controller.text;
    final selection = controller.selection;
    final validSelection = selection.start >= 0 &&
        selection.end >= selection.start &&
        selection.end <= text.length;
    final start = validSelection ? selection.start : text.length;
    final end = validSelection ? selection.end : text.length;
    final insert = field.friendly;
    final updated = text.replaceRange(start, end, insert);
    controller.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + insert.length),
    );
    setState(() {});
  }

  Widget _insertMenu(TextEditingController controller) {
    return PopupMenuButton<_TemplateField>(
      tooltip: 'Chèn thông tin tự động',
      onSelected: (field) => _insertToken(controller, field),
      itemBuilder: (context) => [
        for (final field in _availableFields)
          PopupMenuItem<_TemplateField>(
            value: field,
            child: Row(
              children: [
                Icon(field.icon, size: 18, color: _blue),
                const SizedBox(width: 10),
                Text(field.label),
              ],
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: const Color(0xFFEEF5FF),
          borderRadius: BorderRadius.circular(11),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.add_circle_outline, color: _blue, size: 18),
            SizedBox(width: 7),
            Text(
              'Chèn thông tin',
              style: TextStyle(color: _navy, fontWeight: FontWeight.w600),
            ),
            SizedBox(width: 3),
            Icon(Icons.arrow_drop_down, color: _blue),
          ],
        ),
      ),
    );
  }

  Widget _fieldHeader(String label, TextEditingController controller) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: _navy, fontSize: 14, fontWeight: FontWeight.w700,
            ),
          ),
          _insertMenu(controller),
        ],
      ),
    );
  }

  Widget _composeView() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Tên mẫu thư',
            style: TextStyle(color: _navy, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _name,
            maxLength: 100,
            validator: _required,
            decoration: const InputDecoration(
              hintText: 'Ví dụ: Mời phỏng vấn vòng kỹ thuật',
            ),
          ),
          const SizedBox(height: 12),
          _fieldHeader('Tiêu đề thư', _subject),
          TextFormField(
            controller: _subject,
            maxLength: 200,
            validator: _required,
            decoration: const InputDecoration(
              hintText: 'Ví dụ: Thư mời phỏng vấn vị trí...',
            ),
          ),
          const SizedBox(height: 14),
          _fieldHeader('Nội dung thư', _body),
          TextFormField(
            controller: _body,
            minLines: 9,
            maxLines: 15,
            maxLength: 6000,
            validator: _required,
            decoration: const InputDecoration(
              hintText: 'Viết lời chào, nội dung lời mời và lời kết...',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 9),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F6FF),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.tips_and_updates_outlined, color: _blue, size: 19),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Đặt con trỏ vào nơi cần điền thông tin, sau đó chọn '
                    '“Chèn thông tin”. Ví dụ: [Tên ứng viên] sẽ tự đổi thành '
                    'tên thật khi gửi thư. Bạn không cần gõ ký hiệu đặc biệt.',
                    style: TextStyle(color: _navy, fontSize: 12, height: 1.5),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: _makeDefault,
            onChanged: widget.existing?.isDefault == true
                ? null
                : (value) => setState(() => _makeDefault = value),
            title: const Text('Đặt làm mẫu mặc định'),
            subtitle: const Text('Salio ưu tiên chọn mẫu này khi đặt lịch.'),
          ),
        ],
      ),
    );
  }

  Widget _previewView() {
    final subject = _demoPreview(_subject.text.trim());
    final body = _demoPreview(_body.text.trim());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFEAF4FF),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Row(
            children: [
              Icon(Icons.info_outline, color: _blue, size: 18),
              SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Đây là thư xem trước với dữ liệu ví dụ. Khi gửi thật, '
                  'Salio sẽ điền thông tin từ hồ sơ ứng tuyển và lịch đã chọn.',
                  style: TextStyle(fontSize: 12, color: _navy, height: 1.5),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 15),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: _border),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('TIÊU ĐỀ', style: TextStyle(color: _muted, fontSize: 11)),
              const SizedBox(height: 6),
              SelectableText(
                subject.isEmpty ? '(Chưa nhập tiêu đề)' : subject,
                style: const TextStyle(
                  color: _navy, fontSize: 18, fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 15),
              const Divider(),
              const SizedBox(height: 13),
              SelectableText(
                body.isEmpty ? '(Chưa nhập nội dung)' : body,
                style: const TextStyle(color: _navy, height: 1.7, fontSize: 14),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _fillExample() async {
    if (_subject.text.isNotEmpty || _body.text.isNotEmpty) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Dùng mẫu gợi ý?'),
          content: const Text('Nội dung đang soạn sẽ được thay bằng mẫu gợi ý.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Quay lại'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Đồng ý'),
            ),
          ],
        ),
      );
      if (replace != true || !mounted) return;
    }
    setState(() {
      if (_name.text.isEmpty) _name.text = 'Thư mời phỏng vấn tiêu chuẩn';
      _subject.text = _sampleSubject;
      _body.text = _sampleBody;
      _preview = false;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    // Kiểm tra bằng controller để vẫn lưu được từ tab Xem trước.
    if (_name.text.trim().isEmpty ||
        _subject.text.trim().isEmpty ||
        _body.text.trim().isEmpty) {
      setState(() {
        _error = 'Vui lòng nhập tên mẫu, tiêu đề và nội dung thư.';
        _preview = false;
      });
      return;
    }
    final storedSubject = _toStored(_subject.text.trim());
    final storedBody = _toStored(_body.text.trim());
    if (_name.text.trim().length > 100 ||
        storedSubject.length > 200 ||
        storedBody.length > 6000) {
      setState(() {
        _error = 'Tên mẫu, tiêu đề hoặc nội dung vượt giới hạn cho phép.';
        _preview = false;
      });
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.api.saveTemplate(
        id: widget.existing?.id,
        name: _name.text.trim(),
        subject: storedSubject,
        body: storedBody,
        isDefault: _makeDefault,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 780,
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 12, 12),
              child: Row(
                children: [
                  const Icon(Icons.mail_outline_rounded, color: _blue),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      widget.existing == null
                          ? 'Tạo mẫu thư mới'
                          : 'Chỉnh sửa mẫu thư',
                      style: const TextStyle(
                        color: _navy, fontWeight: FontWeight.w800, fontSize: 20,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Đóng',
                    onPressed: _saving ? null : () => Navigator.pop(context, false),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('Soạn mẫu'),
                    avatar: const Icon(Icons.edit_note_outlined, size: 18),
                    selected: !_preview,
                    onSelected: (_) => setState(() => _preview = false),
                  ),
                  ChoiceChip(
                    label: const Text('Xem trước'),
                    avatar: const Icon(Icons.visibility_outlined, size: 18),
                    selected: _preview,
                    onSelected: (_) => setState(() => _preview = true),
                  ),
                  if (widget.existing == null)
                    TextButton.icon(
                      onPressed: _fillExample,
                      icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                      label: const Text('Dùng mẫu gợi ý'),
                    ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(19),
                child: _preview ? _previewView() : _composeView(),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 7),
                child: Text(
                  _error!,
                  style: const TextStyle(color: Color(0xFFB95768), fontSize: 12),
                ),
              ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 9,
                children: [
                  TextButton(
                    onPressed: _saving ? null : () => Navigator.pop(context, false),
                    child: const Text('Hủy'),
                  ),
                  if (_saving)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.save_outlined, size: 18),
                    label: Text(_saving ? 'Đang lưu...' : 'Lưu mẫu thư'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
