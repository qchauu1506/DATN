import 'package:flutter/material.dart';

import '../../data/admin_moderation_api.dart';
import 'admin_moderation_detail_screen.dart';
import '../categories/admin_categories_panel.dart';

/// Admin -> Kiểm duyệt. Không thay thế Dashboard hay bảng Tài khoản cũ.
class AdminModerationPanel extends StatefulWidget {
  final String accessToken;

  const AdminModerationPanel({
    super.key,
    required this.accessToken,
  });

  @override
  State<AdminModerationPanel> createState() => _AdminModerationPanelState();
}

class _AdminModerationPanelState extends State<AdminModerationPanel> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF5F8FE),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFE8E6FB), Color(0xFFF7FAFF)],
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.admin_panel_settings_rounded,
                              color: Color(0xFF7566C6), size: 28),
                          SizedBox(width: 11),
                          Expanded(
                            child: Text(
                              'Kiểm duyệt hệ thống',
                              style: TextStyle(
                                color: Color(0xFF24365A),
                                fontWeight: FontWeight.w800,
                                fontSize: 22,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      const Text(
                        'Quản lý doanh nghiệp, tin tuyển dụng và danh mục ngành nghề.',
                        style: TextStyle(color: Color(0xFF75839C)),
                      ),
                      const SizedBox(height: 16),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: SegmentedButton<int>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment<int>(
                              value: 0,
                              icon: Icon(Icons.apartment_rounded),
                              label: Text('Công ty'),
                            ),
                            ButtonSegment<int>(
                              value: 1,
                              icon: Icon(Icons.work_outline_rounded),
                              label: Text('Tin tuyển dụng'),
                            ),
                            ButtonSegment<int>(
                              value: 2,
                              icon: Icon(Icons.category_outlined),
                              label: Text('Danh mục ngành nghề'),
                            ),
                          ],
                          selected: {_selected},
                          onSelectionChanged: (selected) => setState(() {
                            _selected = selected.first;
                          }),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: _selected == 2
                ? AdminCategoriesPanel(
                    key: const ValueKey('admin-categories'),
                    accessToken: widget.accessToken,
                  )
                : _ModerationTable(
                    key: ValueKey(_selected),
                    accessToken: widget.accessToken,
                    companies: _selected == 0,
                  ),
          ),
        ],
      ),
    );
  }
}

class _ModerationTable extends StatefulWidget {
  final String accessToken;
  final bool companies;

  const _ModerationTable({
    super.key,
    required this.accessToken,
    required this.companies,
  });

  @override
  State<_ModerationTable> createState() => _ModerationTableState();
}

class _ModerationTableState extends State<_ModerationTable> {
  static const _navy = Color(0xFF24365A);
  static const _purple = Color(0xFF7566C6);
  static const _muted = Color(0xFF75839C);
  static const _border = Color(0xFFE4E9F2);

  late final AdminModerationApi _api;
  final _search = TextEditingController();
  List<ModerationItem> _items = [];
  String _keyword = '';
  String _status = '';
  String? _error;
  int _page = 1;
  int _pageSize = 10;
  int _total = 0;
  int _totalPages = 1;
  int _requestVersion = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _api = AdminModerationApi(widget.accessToken);
    _load();
  }

  @override
  void dispose() {
    _requestVersion++;
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final current = ++_requestVersion;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _api.list(
        companies: widget.companies,
        page: _page,
        limit: _pageSize,
        keyword: _keyword,
        status: _status,
      );
      if (!mounted || current != _requestVersion) return;
      setState(() {
        _items = result.items;
        _total = result.total;
        _totalPages = result.totalPages < 1 ? 1 : result.totalPages;
      });
    } catch (error) {
      if (!mounted || current != _requestVersion) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted && current == _requestVersion) {
        setState(() => _loading = false);
      }
    }
  }

  void _applySearch() {
    setState(() {
      _keyword = _search.text.trim();
      _page = 1;
    });
    _load();
  }

  void _changeStatus(String? value) {
    setState(() {
      _status = value ?? '';
      _page = 1;
    });
    _load();
  }

  Future<void> _openDetail(ModerationItem item) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => AdminModerationDetailScreen(
          accessToken: widget.accessToken,
          companies: widget.companies,
          id: item.id,
        ),
      ),
    );
    if (mounted) await _load();
  }

  String _date(DateTime? value) {
    if (value == null) return 'Chưa có dữ liệu';
    final d = value.toLocal();
    String pad(int n) => '$n'.padLeft(2, '0');
    return '${pad(d.day)}/${pad(d.month)}/${d.year}';
  }

  String _statusLabel(String value) => switch (value) {
        'active' => 'Đang hoạt động',
        'suspended' => 'Đã khóa',
        'draft' => 'Bản nháp',
        'published' => 'Đã xuất bản',
        'closed' => 'Đã đóng',
        'removed' => 'Đã gỡ bởi Admin',
        _ => value,
      };

  Color _statusColor(String value) => switch (value) {
        'active' || 'published' => const Color(0xFF24836C),
        'suspended' || 'closed' || 'removed' => const Color(0xFFB75A69),
        _ => const Color(0xFF986E2E),
      };

  Widget _chip(String label, String status) {
    final color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label, style: TextStyle(
        fontSize: 12, fontWeight: FontWeight.w700, color: color,
      )),
    );
  }

  Widget _filters() {
    final statuses = widget.companies
        ? const {'': 'Tất cả trạng thái', 'active': 'Đang hoạt động', 'suspended': 'Đã khóa'}
        : const {'': 'Tất cả trạng thái', 'draft': 'Bản nháp', 'published': 'Đã xuất bản', 'closed': 'Đã đóng', 'removed': 'Đã gỡ bởi Admin'};
    final search = TextField(
      controller: _search,
      onSubmitted: (_) => _applySearch(),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: widget.companies ? 'Tìm tên công ty, email, ngành nghề...' : 'Tìm tiêu đề tin hoặc tên công ty...',
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: IconButton(
          tooltip: 'Tìm kiếm',
          onPressed: _applySearch,
          icon: const Icon(Icons.arrow_forward_rounded),
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
    final status = DropdownButtonFormField<String>(
      key: ValueKey('${widget.companies}:$_status'),
      initialValue: _status,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Trạng thái',
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      items: statuses.entries
          .map((entry) => DropdownMenuItem<String>(
                value: entry.key,
                child: Text(entry.value, overflow: TextOverflow.ellipsis),
              ))
          .toList(),
      onChanged: _changeStatus,
    );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: LayoutBuilder(builder: (_, box) {
        if (box.maxWidth < 620) {
          return Column(children: [search, const SizedBox(height: 12), status]);
        }
        return Row(children: [
          Expanded(flex: 3, child: search),
          const SizedBox(width: 12),
          Expanded(flex: 2, child: status),
        ]);
      }),
    );
  }

  Widget _table() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(18),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columnSpacing: 22,
            horizontalMargin: 18,
            dataRowMinHeight: 62,
            dataRowMaxHeight: 80,
            headingRowHeight: 53,
            showCheckboxColumn: false,
            headingRowColor: WidgetStateProperty.all(const Color(0xFFF0F2FC)),
            columns: widget.companies
                ? const [
                    DataColumn(label: Text('Công ty')),
                    DataColumn(label: Text('Nhà tuyển dụng')),
                    DataColumn(label: Text('Trạng thái')),
                    DataColumn(label: Text('Số tin')),
                    DataColumn(label: Text('Ngày tạo')),
                    DataColumn(label: Text('Chi tiết')),
                  ]
                : const [
                    DataColumn(label: Text('Tin tuyển dụng')),
                    DataColumn(label: Text('Công ty')),
                    DataColumn(label: Text('Trạng thái')),
                    DataColumn(label: Text('Hạn nhận CV')),
                    DataColumn(label: Text('Ngày tạo')),
                    DataColumn(label: Text('Chi tiết')),
                  ],
            rows: _items.map((item) {
              final name = item.title.isEmpty ? 'Chưa cập nhật' : item.title;
              return DataRow(
                key: ValueKey('${widget.companies}-${item.id}'),
                onSelectChanged: (_) => _openDetail(item),
                cells: [
                  DataCell(SizedBox(
                    width: 220,
                    child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: _navy, fontWeight: FontWeight.w700)),
                  )),
                  DataCell(SizedBox(
                    width: 185,
                    child: Text(item.subtitle.isEmpty ? 'Chưa có dữ liệu' : item.subtitle,
                        maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: _muted)),
                  )),
                  DataCell(_chip(_statusLabel(item.status), item.status)),
                  DataCell(Text(widget.companies
                      ? '${item.data['jobCount'] ?? 0}'
                      : _date(DateTime.tryParse('${item.data['applicationDeadline'] ?? ''}')))),
                  DataCell(Text(_date(item.createdAt))),
                  DataCell(TextButton.icon(
                    onPressed: () => _openDetail(item),
                    icon: const Icon(Icons.visibility_outlined, size: 18),
                    label: const Text('Xem chi tiết'),
                  )),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  Widget _footer() {
    final first = _total == 0 ? 0 : (_page - 1) * _pageSize + 1;
    final last = (_page * _pageSize).clamp(0, _total);
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          const Text('Hiển thị', style: TextStyle(fontSize: 13, color: _muted)),
          const SizedBox(width: 10),
          DropdownButton<int>(
            isDense: true,
            value: _pageSize,
            items: const [5, 10, 20, 50]
                .map((value) => DropdownMenuItem<int>(value: value, child: Text('$value dòng')))
                .toList(),
            onChanged: _loading ? null : (value) {
              if (value == null || value == _pageSize) return;
              setState(() { _pageSize = value; _page = 1; });
              _load();
            },
          ),
        ]),
        Row(mainAxisSize: MainAxisSize.min, children: [
          Text('$first–$last / $_total', style: const TextStyle(fontSize: 13, color: _muted)),
          IconButton(
            tooltip: 'Trang trước',
            onPressed: _loading || _page <= 1 ? null : () {
              setState(() => _page--);
              _load();
            },
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Text('$_page / $_totalPages', style: const TextStyle(fontWeight: FontWeight.w700)),
          IconButton(
            tooltip: 'Trang sau',
            onPressed: _loading || _page >= _totalPages ? null : () {
              setState(() => _page++);
              _load();
            },
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ]),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          Center(child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _filters(),
                const SizedBox(height: 18),
                Row(children: [
                  Expanded(child: Text(
                    '${widget.companies ? 'Công ty' : 'Tin tuyển dụng'}: $_total kết quả',
                    style: const TextStyle(color: _navy, fontSize: 18,
                        fontWeight: FontWeight.w800),
                  )),
                  IconButton(
                    tooltip: 'Làm mới',
                    onPressed: _loading ? null : _load,
                    icon: const Icon(Icons.refresh_rounded, color: _purple),
                  ),
                ]),
                const SizedBox(height: 10),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_error != null)
                  Card(child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(children: [
                      Text(_error!, style: const TextStyle(color: Color(0xFFB75A69))),
                      const SizedBox(height: 12),
                      OutlinedButton(onPressed: _load, child: const Text('Thử lại')),
                    ]),
                  ))
                else if (_items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(35),
                    child: Center(child: Text('Không tìm thấy dữ liệu phù hợp.')),
                  )
                else
                  _table(),
                if (!_loading && _error == null) ...[
                  const SizedBox(height: 14),
                  _footer(),
                ],
              ],
            ),
          )),
        ],
      ),
    );
  }
}

