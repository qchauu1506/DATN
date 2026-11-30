import 'package:flutter/material.dart';

import '../../data/admin_categories_api.dart';

class AdminCategoriesPanel extends StatefulWidget {
  final String accessToken;
  const AdminCategoriesPanel({super.key, required this.accessToken});

  @override
  State<AdminCategoriesPanel> createState() => _AdminCategoriesPanelState();
}

class _AdminCategoriesPanelState extends State<AdminCategoriesPanel> {
  static const _ink = Color(0xFF263757);
  static const _muted = Color(0xFF73819A);
  static const _purple = Color(0xFF7566C6);
  static const _border = Color(0xFFE2E8F3);

  late final AdminCategoriesApi _api;
  final _search = TextEditingController();
  List<AdminCategory> _items = [];
  String _keyword = '';
  String _status = '';
  String? _error;
  int _page = 1;
  int _totalPages = 1;
  int _total = 0;
  int _active = 0;
  int _hidden = 0;
  int _limit = 10;
  int _version = 0;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _api = AdminCategoriesApi(widget.accessToken);
    _load();
  }

  @override
  void dispose() {
    _version++;
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final version = ++_version;
    setState(() { _loading = true; _error = null; });
    try {
      final result = await _api.getCategories(
        page: _page, limit: _limit, keyword: _keyword, status: _status,
      );
      if (!mounted || version != _version) return;
      setState(() {
        _items = result.categories;
        _total = result.total;
        _totalPages = result.totalPages < 1 ? 1 : result.totalPages;
        _active = result.active;
        _hidden = result.hidden;
      });
    } catch (error) {
      if (!mounted || version != _version) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted && version == _version) setState(() => _loading = false);
    }
  }

  void _notify(String text, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(text),
      backgroundColor: isError ? const Color(0xFFC15463) : const Color(0xFF278C75),
    ));
  }

  Future<void> _edit([AdminCategory? category]) async {
    if (_busy) return;
    final name = TextEditingController(text: category?.name ?? '');
    String? validation;
    final result = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(category == null ? 'Thêm danh mục ngành nghề' : 'Đổi tên danh mục'),
          content: SizedBox(
            width: 420,
            child: TextField(
              controller: name,
              autofocus: true,
              maxLength: 100,
              decoration: InputDecoration(
                labelText: 'Tên danh mục',
                hintText: 'Ví dụ: Công nghệ thông tin',
                errorText: validation,
                border: const OutlineInputBorder(),
              ),
              onSubmitted: (_) {
                final text = name.text.trim();
                if (text.length < 2) {
                  setDialogState(() => validation = 'Nhập ít nhất 2 ký tự.');
                } else {
                  Navigator.pop(context, text);
                }
              },
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hủy')),
            FilledButton.icon(
              onPressed: () {
                final text = name.text.trim();
                if (text.length < 2) {
                  setDialogState(() => validation = 'Nhập ít nhất 2 ký tự.');
                } else {
                  Navigator.pop(context, text);
                }
              },
              icon: const Icon(Icons.save_outlined, size: 18),
              label: Text(category == null ? 'Thêm danh mục' : 'Lưu thay đổi'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    if (result == null || !mounted) return;
    setState(() => _busy = true);
    try {
      if (category == null) {
        await _api.createCategory(result);
      } else {
        await _api.renameCategory(category.id, result);
      }
      if (!mounted) return;
      _notify(category == null ? 'Đã tạo danh mục.' : 'Đã cập nhật danh mục.');
      if (category == null) _page = 1;
      await _load();
    } catch (error) {
      _notify(error.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggle(AdminCategory category) async {
    if (_busy) return;
    final next = !category.isActive;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(next ? 'Hiện lại danh mục?' : 'Ẩn danh mục?'),
        content: Text(next
            ? 'Nhà tuyển dụng sẽ có thể chọn lại "${category.name}" khi đăng tin.'
            : 'Nhà tuyển dụng sẽ không thể chọn "${category.name}" cho tin mới. ${category.jobCount} tin đã có vẫn được lưu và không bị xóa.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(next ? 'Hiện lại' : 'Ẩn danh mục')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await _api.setActive(category.id, next);
      if (!mounted) return;
      _notify(next ? 'Đã hiện lại danh mục.' : 'Đã ẩn danh mục.');
      await _load();
    } catch (error) {
      _notify(error.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _badge(AdminCategory item) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
    decoration: BoxDecoration(
      color: item.isActive ? const Color(0xFFE8F6F0) : const Color(0xFFF1F2F5),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(item.isActive ? 'Đang hiển thị' : 'Đã ẩn',
      style: TextStyle(color: item.isActive ? const Color(0xFF257A60) : _muted,
          fontSize: 12, fontWeight: FontWeight.w700)),
  );

  // Hai nút luôn nằm ngang, có kích thước cố định.
  // Không dùng Wrap trong DataCell vì có thể tự xuống dòng khi cột hẹp.
  Widget _actions(AdminCategory item) => SizedBox(
    width: 96,
    height: 40,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 40,
          height: 40,
          child: IconButton(
            tooltip: 'Đổi tên danh mục',
            onPressed: _busy ? null : () => _edit(item),
            icon: const Icon(Icons.edit_outlined, size: 19),
            color: _purple,
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xFFF2EEFF),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
              padding: EdgeInsets.zero,
            ),
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 40,
          height: 40,
          child: IconButton(
            tooltip: item.isActive ? 'Ẩn danh mục' : 'Hiện lại danh mục',
            onPressed: _busy ? null : () => _toggle(item),
            icon: Icon(
              item.isActive
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              size: 19,
            ),
            color: item.isActive
                ? const Color(0xFFB8794F)
                : const Color(0xFF2B8C72),
            style: IconButton.styleFrom(
              backgroundColor: item.isActive
                  ? const Color(0xFFFFF2E7)
                  : const Color(0xFFE8F6F0),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
              padding: EdgeInsets.zero,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _card(AdminCategory item) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: Colors.white,
      borderRadius: BorderRadius.circular(18), border: Border.all(color: _border)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: const Color(0xFFF0EDFF), borderRadius: BorderRadius.circular(12)),
          child: const Icon(Icons.category_outlined, color: _purple)),
        const SizedBox(width: 12),
        Expanded(child: Text(item.name, style: const TextStyle(color: _ink, fontSize: 16, fontWeight: FontWeight.w800))),
        _badge(item),
      ]),
      const SizedBox(height: 12),
      Text('Mã: ${item.slug}', style: const TextStyle(fontSize: 12, color: _muted)),
      const SizedBox(height: 6),
      Text('${item.jobCount} tin tuyển dụng sử dụng danh mục này',
          style: const TextStyle(fontSize: 12, color: _muted)),
      const Divider(height: 22, color: _border),
      Align(alignment: Alignment.centerRight, child: _actions(item)),
    ]),
  );

  Widget _table() => Container(
    width: double.infinity,
    decoration: BoxDecoration(color: Colors.white,
      borderRadius: BorderRadius.circular(18), border: Border.all(color: _border)),
    clipBehavior: Clip.antiAlias,
    child: LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: constraints.maxWidth),
          child: DataTable(
            showCheckboxColumn: false,
            columnSpacing: 24,
        headingRowColor: WidgetStateProperty.all(const Color(0xFFF2F3FC)),
        columns: const [
          DataColumn(label: Text('Danh mục')),
          DataColumn(label: Text('Mã (slug)')),
          DataColumn(label: Text('Số tin')),
          DataColumn(label: Text('Trạng thái')),
          DataColumn(label: SizedBox(width: 96, child: Text('Thao tác'))),
        ],
        rows: _items.map((item) => DataRow(cells: [
          DataCell(SizedBox(width: 210, child: Text(item.name,
              style: const TextStyle(color: _ink, fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis))),
          DataCell(SizedBox(width: 190, child: Text(item.slug, overflow: TextOverflow.ellipsis))),
          DataCell(Text('${item.jobCount}')),
          DataCell(_badge(item)),
          DataCell(SizedBox(width: 96, child: _actions(item))),
        ])).toList(),
          ),
        ),
      ),
    ),
  );

  Widget _toolbar() => LayoutBuilder(builder: (context, constraints) {
    final narrow = constraints.maxWidth < 620;
    final search = TextField(
      controller: _search,
      onSubmitted: (value) { _keyword = value.trim(); _page = 1; _load(); },
      decoration: InputDecoration(
        hintText: 'Tìm danh mục ngành nghề...',
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: IconButton(
          tooltip: 'Tìm kiếm',
          icon: const Icon(Icons.arrow_forward_rounded),
          onPressed: () { _keyword = _search.text.trim(); _page = 1; _load(); },
        ),
        filled: true, fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _border)),
      ),
    );
    final filter = DropdownButtonFormField<String>(
      key: ValueKey('category-status-$_status'),
      initialValue: _status,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Trạng thái', border: OutlineInputBorder()),
      items: const [
        DropdownMenuItem(value: '', child: Text('Tất cả')),
        DropdownMenuItem(value: 'active', child: Text('Đang hiển thị')),
        DropdownMenuItem(value: 'hidden', child: Text('Đã ẩn')),
      ],
      onChanged: (value) { _status = value ?? ''; _page = 1; _load(); },
    );
    return narrow
        ? Column(children: [search, const SizedBox(height: 12), filter])
        : Row(children: [Expanded(flex: 3, child: search), const SizedBox(width: 12), Expanded(flex: 2, child: filter)]);
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF5F8FE),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Danh mục ngành nghề', style: TextStyle(color: _ink, fontSize: 20, fontWeight: FontWeight.w800)),
                    SizedBox(height: 5),
                    Text('Quản lý danh mục dùng trong đăng tin tuyển dụng.',
                      style: TextStyle(color: _muted, fontSize: 12)),
                  ])),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _busy ? null : () => _edit(),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Thêm mới'),
                    style: FilledButton.styleFrom(backgroundColor: _purple),
                  ),
                ]),
                const SizedBox(height: 13),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  Chip(label: Text('Tất cả: ${_active + _hidden}')),
                  Chip(label: Text('Đang hiện: $_active')),
                  Chip(label: Text('Đã ẩn: $_hidden')),
                ]),
                const SizedBox(height: 14),
                _toolbar(),
              ]),
            ),
            Expanded(child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                ? Center(child: Padding(padding: const EdgeInsets.all(20),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFB45162))),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(onPressed: _load,
                        icon: const Icon(Icons.refresh_rounded), label: const Text('Thử lại')),
                    ])))
                : _items.isEmpty
                  ? const Center(child: Text('Không có danh mục phù hợp.', style: TextStyle(color: _muted)))
                  : LayoutBuilder(builder: (context, box) => ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                      children: [box.maxWidth < 740
                        ? Column(children: _items.map(_card).toList())
                        : _table()],
                    ))),
            Padding(padding: const EdgeInsets.fromLTRB(20, 10, 20, 16), child: Row(children: [
              Text('$_total kết quả', style: const TextStyle(color: _muted, fontSize: 12)),
              const Spacer(),
              IconButton(tooltip: 'Trang trước',
                onPressed: _loading || _page <= 1 ? null : () { _page--; _load(); },
                icon: const Icon(Icons.chevron_left_rounded)),
              Text('$_page / $_totalPages', style: const TextStyle(color: _ink, fontWeight: FontWeight.w700)),
              IconButton(tooltip: 'Trang sau',
                onPressed: _loading || _page >= _totalPages ? null : () { _page++; _load(); },
                icon: const Icon(Icons.chevron_right_rounded)),
              PopupMenuButton<int>(
                tooltip: 'Số dòng mỗi trang',
                initialValue: _limit,
                onSelected: (value) { _limit = value; _page = 1; _load(); },
                itemBuilder: (_) => [10, 20, 30].map((n) => PopupMenuItem(value: n, child: Text('$n/trang'))).toList(),
                child: Padding(padding: const EdgeInsets.all(8),
                  child: Text('$_limit/trang', style: const TextStyle(color: _purple, fontWeight: FontWeight.w700))),
              ),
            ])),
          ]),
        ),
      ),
    );
  }
}
