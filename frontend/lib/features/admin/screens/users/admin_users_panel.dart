import 'package:flutter/material.dart';

import '../../data/admin_user_api.dart';
import 'admin_user_avatar.dart';
import 'admin_user_detail_screen.dart';

class AdminUsersPanel extends StatefulWidget {
  final String accessToken;

  const AdminUsersPanel({
    super.key,
    required this.accessToken,
  });

  @override
  State<AdminUsersPanel> createState() => _AdminUsersPanelState();
}

class _AdminUsersPanelState extends State<AdminUsersPanel> {
  static const _purple = Color(0xFF7566C6);
  static const _navy = Color(0xFF24365A);
  static const _muted = Color(0xFF75839C);
  static const _border = Color(0xFFE4E9F2);
  static const _background = Color(0xFFF5F8FE);

  late final AdminUserApi _api;
  final TextEditingController _search = TextEditingController();

  List<AdminManagedUser> _users = [];
  String _keyword = '';
  String _role = '';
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
    _api = AdminUserApi(widget.accessToken);
    _load();
  }

  @override
  void dispose() {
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
      final result = await _api.getUsers(
        page: _page,
        limit: _pageSize,
        keyword: _keyword,
        role: _role,
        status: _status,
      );
      if (!mounted || current != _requestVersion) return;
      setState(() {
        _users = result.users;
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
    final value = _search.text.trim();
    setState(() {
      _keyword = value;
      _page = 1;
    });
    _load();
  }

  void _changeRole(String? value) {
    setState(() {
      _role = value ?? '';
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

  Future<void> _openUser(AdminManagedUser user) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => AdminUserDetailScreen(
          accessToken: widget.accessToken,
          userId: user.id,
        ),
      ),
    );

    if (!mounted) return;
    if (changed == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã cập nhật trạng thái tài khoản.'),
        ),
      );
      await _load();
    }
  }

  Color _roleColor(String role) => role == 'recruiter'
      ? const Color(0xFF327DC2)
      : const Color(0xFF7B68C9);

  Color _statusColor(String status) => status == 'active'
      ? const Color(0xFF25846C)
      : const Color(0xFFC26369);

  Widget _tag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _header() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFEAE7FF), Color(0xFFF7F8FF)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: const Row(
        children: [
          CircleAvatar(
            radius: 25,
            backgroundColor: Colors.white,
            child: Icon(Icons.manage_accounts_rounded, color: _purple, size: 27),
          ),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Quản lý tài khoản',
                  style: TextStyle(
                    color: _navy,
                    fontWeight: FontWeight.w800,
                    fontSize: 22,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Tìm kiếm, xem thông tin, khóa hoặc mở khóa tài khoản.',
                  style: TextStyle(color: _muted, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filters() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _applySearch(),
            decoration: InputDecoration(
              hintText: 'Tìm theo họ tên hoặc email...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: IconButton(
                tooltip: 'Tìm kiếm',
                onPressed: _applySearch,
                icon: const Icon(Icons.arrow_forward_rounded),
              ),
            ),
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, box) {
              final role = _dropdown(
                label: 'Loại tài khoản',
                value: _role,
                values: const {
                  '': 'Tất cả vai trò',
                  'candidate': 'Ứng viên',
                  'recruiter': 'Nhà tuyển dụng',
                },
                onChanged: _changeRole,
              );
              final status = _dropdown(
                label: 'Trạng thái',
                value: _status,
                values: const {
                  '': 'Tất cả trạng thái',
                  'active': 'Đang hoạt động',
                  'suspended': 'Đã khóa',
                },
                onChanged: _changeStatus,
              );
              if (box.maxWidth < 560) {
                return Column(
                  children: [role, const SizedBox(height: 12), status],
                );
              }
              return Row(
                children: [
                  Expanded(child: role),
                  const SizedBox(width: 12),
                  Expanded(child: status),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _dropdown({
    required String label,
    required String value,
    required Map<String, String> values,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: _navy,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 7),
        DropdownButtonFormField<String>(
          key: ValueKey('$label:$value'),
          initialValue: value,
          isExpanded: true,
          decoration: const InputDecoration(
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          ),
          items: values.entries
              .map((e) => DropdownMenuItem<String>(
                    value: e.key,
                    child: Text(e.value, overflow: TextOverflow.ellipsis),
                  ))
              .toList(),
          onChanged: onChanged,
        ),
      ],
    );
  }

  String _dateText(DateTime? value) {
    if (value == null) return 'Chưa có dữ liệu';
    final d = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year} '
        '${two(d.hour)}:${two(d.minute)}';
  }

  // Bảng tài khoản: các dòng nằm trong DataTable, không dùng card từng người.
  // Cuộn ngang khi chiều rộng màn hình nhỏ hơn tổng độ rộng cột.
  Widget _usersTable() {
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
            columnSpacing: 24,
            horizontalMargin: 18,
            headingRowHeight: 53,
            dataRowMinHeight: 68,
            dataRowMaxHeight: 78,
            showCheckboxColumn: false,
            headingRowColor: WidgetStateProperty.all(const Color(0xFFF0F2FC)),
            columns: const [
              DataColumn(label: Text('Tài khoản')),
              DataColumn(label: Text('Email')),
              DataColumn(label: Text('Vai trò')),
              DataColumn(label: Text('Trạng thái')),
              DataColumn(label: Text('Ngày tạo')),
              DataColumn(label: Text('Thao tác')),
            ],
            rows: _users.map((user) {
              final displayName = user.fullName.trim().isEmpty
                  ? 'Chưa cập nhật họ tên' : user.fullName;
              return DataRow(
                key: ValueKey('account-${user.id}'),
                onSelectChanged: (_) => _openUser(user),
                cells: [
                  DataCell(Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AdminUserAvatar(
                        key: ValueKey('avatar-${user.id}'),
                        accessToken: widget.accessToken,
                        userId: user.id,
                        role: user.role,
                        radius: 20,
                      ),
                      const SizedBox(width: 11),
                      SizedBox(
                        width: 145,
                        child: Text(displayName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700, color: _navy,
                          ),
                        ),
                      ),
                    ],
                  )),
                  DataCell(SizedBox(
                    width: 185,
                    child: Text(user.email,
                      maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _muted),
                    ),
                  )),
                  DataCell(_tag(user.roleLabel, _roleColor(user.role))),
                  DataCell(_tag(user.statusLabel, _statusColor(user.status))),
                  DataCell(Text(_dateText(user.createdAt),
                      style: const TextStyle(color: _muted))),
                  DataCell(TextButton.icon(
                    onPressed: () => _openUser(user),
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

  Widget _pageSizePicker() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('Hiển thị', style: TextStyle(color: _muted, fontSize: 13)),
        const SizedBox(width: 8),
        DropdownButton<int>(
          value: _pageSize,
          isDense: true,
          items: const [5, 10, 20, 50]
              .map((n) => DropdownMenuItem<int>(
                    value: n, child: Text('$n dòng'),
                  ))
              .toList(),
          onChanged: _loading ? null : (value) {
            if (value == null || value == _pageSize) return;
            setState(() { _pageSize = value; _page = 1; });
            _load();
          },
        ),
      ],
    );
  }

  Widget _pagination() {
    final first = _total == 0 ? 0 : (_page - 1) * _pageSize + 1;
    final last = _page * _pageSize > _total ? _total : _page * _pageSize;
    return Wrap(
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      runSpacing: 6,
      children: [
        Text('$first–$last / $_total',
          style: const TextStyle(color: _muted, fontSize: 13)),
        IconButton(
          tooltip: 'Trang trước',
          onPressed: _loading || _page <= 1 ? null : () {
            setState(() => _page--);
            _load();
          },
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Text('Trang $_page/$_totalPages',
          style: const TextStyle(color: _navy, fontWeight: FontWeight.w700)),
        IconButton(
          tooltip: 'Trang tiếp',
          onPressed: _loading || _page >= _totalPages ? null : () {
            setState(() => _page++);
            _load();
          },
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _background,
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(19),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1080),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _header(),
                    const SizedBox(height: 18),
                    _filters(),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Tìm thấy $_total tài khoản',
                            style: const TextStyle(
                              color: _navy,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Làm mới',
                          onPressed: _loading ? null : _load,
                          icon: const Icon(Icons.refresh_rounded, color: _purple),
                        ),
                      ],
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: _pageSizePicker(),
                    ),
                    const SizedBox(height: 12),
                    if (_loading)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(35),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else if (_error != null)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          children: [
                            Text(
                              _error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Color(0xFFBA5768)),
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton(
                              onPressed: _load,
                              child: const Text('Thử lại'),
                            ),
                          ],
                        ),
                      )
                    else if (_users.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(30),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: const Column(
                          children: [
                            Icon(Icons.manage_search_outlined,
                                size: 42, color: _purple),
                            SizedBox(height: 12),
                            Text('Không tìm thấy tài khoản phù hợp.'),
                          ],
                        ),
                      )
                    else
                      _usersTable(),
                    if (!_loading && _error == null) _pagination(),
                    const SizedBox(height: 30),
                    const Text(
                      'Danh sách này chỉ gồm Candidate và Recruiter. '
                      'Tài khoản Admin được bảo vệ và không thể khóa tại đây.',
                      style: TextStyle(color: _muted, fontSize: 12, height: 1.5),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

