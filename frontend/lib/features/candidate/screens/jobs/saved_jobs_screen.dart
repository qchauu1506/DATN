import 'package:flutter/material.dart';

import '../../../../core/widgets/salio_banner.dart';
import '../../../../core/theme/app_theme.dart';

import '../../data/job_model.dart';
import '../../data/saved_jobs_api.dart';
import '../../data/saved_jobs_controller.dart';

import '../../widgets/job_grid.dart';
import '../../widgets/saved_job_button.dart';

class SavedJobsScreen extends StatefulWidget {
  final SavedJobsController controller;
  final ValueChanged<JobModel> onOpen;
  final VoidCallback? onBackToDiscovery;

  const SavedJobsScreen({
    super.key,
    required this.controller,
    required this.onOpen,
    this.onBackToDiscovery,
  });

  @override
  State<SavedJobsScreen> createState() => _SavedJobsScreenState();
}

class _SavedJobsScreenState extends State<SavedJobsScreen> {
  late Future<SavedJobsPageData> _future;

  int _page = 1;
  late int _revision;
  int _request = 0;

  static const _navy = Color(0xFF243B53);
  static const _blue = Color(0xFF426B9C);
  static const _iconColor = Color(0xFF3678D4);
  static const _muted = Color(0xFF64788F);
  static const _line = Color(0xFFD6E0EC);

  @override
  void initState() {
    super.initState();

    _revision = widget.controller.revision;
    widget.controller.addListener(_onChanged);

    _future = _fetch();
    widget.controller.refresh();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  // ======================================
  // CẬP NHẬT DANH SÁCH
  // ======================================

  void _onChanged() {
    if (!mounted || _revision == widget.controller.revision) {
      return;
    }

    _revision = widget.controller.revision;
    _reload();
  }

  Future<SavedJobsPageData> _fetch() async {
    final version = ++_request;
    final page = _page;

    final data = await widget.controller.api.list(page: page);

    final lastPage = data.totalPages < 1 ? 1 : data.totalPages;

    if (page > lastPage && mounted && version == _request) {
      _page = lastPage;

      return widget.controller.api.list(page: lastPage);
    }

    return data;
  }

  void _reload({int? page}) {
    if (!mounted) return;

    setState(() {
      if (page != null) {
        _page = page;
      }

      _future = _fetch();
    });
  }

  Future<void> _refresh() async {
    await widget.controller.refresh();

    if (!mounted) return;

    _reload();

    try {
      await _future;
    } catch (_) {
      // FutureBuilder hiển thị lỗi.
    }
  }

  // ======================================
  // STYLE NÚT BẤM
  // ======================================

  ButtonStyle _primaryButton() {
    return FilledButton.styleFrom(
      backgroundColor: _blue,
      foregroundColor: Colors.white,
      elevation: 0,
      minimumSize: const Size(0, 44),
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    );
  }

  ButtonStyle _outlineButton() {
    return OutlinedButton.styleFrom(
      foregroundColor: _blue,
      backgroundColor: Colors.white,
      minimumSize: const Size(0, 42),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      side: const BorderSide(color: _line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    );
  }

  // ======================================
  // BANNER
  // ======================================

  Widget _banner() {
    return const SalioBannerSlot(
      mobilePadding: 18,
      child: SalioBanner(
        imagePath: 'assets/images/newest_banner.jpg',
        eyebrow: 'SALIO  /  CƠ HỘI CỦA BẠN',
        title: 'Việc làm đã lưu',
        subtitle: 'Xem lại các công việc bạn quan tâm bất cứ lúc nào.',
        mobileMinHeight: 185,
        mobilePadding: 18,
        mobileTitleSize: 25,
      ),
    );
  }

  // ======================================
  // TRẠNG THÁI ĐANG TẢI
  // ======================================

  Widget _loadingState() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 60),
      child: Center(child: CircularProgressIndicator(color: _iconColor)),
    );
  }

  // ======================================
  // TRẠNG THÁI LỖI
  // ======================================

  Widget _errorState(Object? error) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          const Icon(Icons.error_outline_rounded, size: 44, color: _muted),

          const SizedBox(height: 14),

          const Text(
            'Không thể tải danh sách việc làm',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _navy,
              fontSize: 19,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            error.toString(),
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted, fontSize: 14, height: 1.5),
          ),

          const SizedBox(height: 20),

          OutlinedButton.icon(
            onPressed: _refresh,
            style: _outlineButton(),
            icon: const Icon(
              Icons.refresh_rounded,
              color: _iconColor,
              size: 20,
            ),
            label: const Text('Thử lại'),
          ),
        ],
      ),
    );
  }

  // ======================================
  // DANH SÁCH TRỐNG
  // ======================================

  Widget _emptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: const BoxDecoration(
              color: Color(0xFFEDF2F8),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.bookmark_border_rounded,
              size: 38,
              color: _iconColor,
            ),
          ),

          const SizedBox(height: 20),

          const Text(
            'Bạn chưa lưu việc làm nào.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _navy,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 10),

          const Text(
            'Lưu những công việc bạn quan tâm để dễ dàng '
            'xem lại và ứng tuyển khi đã sẵn sàng.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _muted, fontSize: 15, height: 1.6),
          ),

          const SizedBox(height: 24),

          FilledButton.icon(
            onPressed:
                widget.onBackToDiscovery ?? () => Navigator.of(context).pop(),
            style: _primaryButton(),
            icon: const Icon(Icons.search_rounded, size: 21),
            label: const Text('Khám phá việc làm'),
          ),
        ],
      ),
    );
  }

  // ======================================
  // TIÊU ĐỀ DANH SÁCH
  // ======================================

  Widget _listHeader(int total) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const Icon(Icons.bookmarks_outlined, color: _iconColor, size: 25),

        const SizedBox(width: 10),

        Expanded(
          child: Text(
            '$total việc làm đã lưu',
            style: const TextStyle(
              color: _navy,
              fontSize: 20,
              fontWeight: FontWeight.w700,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }

  // ======================================
  // PHÂN TRANG
  // ======================================

  Widget _pagination(int totalPages) {
    if (totalPages <= 1) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            tooltip: 'Trang trước',
            onPressed: _page > 1 ? () => _reload(page: _page - 1) : null,
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: _blue,
              disabledForegroundColor: _muted,
              minimumSize: const Size(40, 40),
              side: const BorderSide(color: _line),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            icon: const Icon(Icons.chevron_left_rounded),
          ),

          const SizedBox(width: 16),

          Text(
            'Trang $_page/$totalPages',
            style: const TextStyle(
              color: _navy,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(width: 16),

          IconButton(
            tooltip: 'Trang sau',
            onPressed: _page < totalPages
                ? () => _reload(page: _page + 1)
                : null,
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: _blue,
              disabledForegroundColor: _muted,
              minimumSize: const Size(40, 40),
              side: const BorderSide(color: _line),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }

  // ======================================
  // DANH SÁCH VIỆC LÀM
  // ======================================

  Widget _buildSavedJobs(SavedJobsPageData data) {
    final jobs = data.items
        .map((item) => item.job)
        .whereType<JobModel>()
        .toList();

    final unavailable = data.items.where((item) => item.job == null).toList();

    if (data.total == 0) {
      return _emptyState();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _listHeader(data.total),

        const SizedBox(height: 16),

        // Danh sách việc làm còn khả dụng.
        if (jobs.isNotEmpty)
          JobGrid(
            jobs: jobs,
            onOpen: widget.onOpen,
            savedJobs: widget.controller,
          ),

        // Danh sách việc làm không còn khả dụng.
        if (unavailable.isNotEmpty) ...[
          const SizedBox(height: 28),

          const Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                color: Color(0xFFB38B52),
                size: 23,
              ),

              SizedBox(width: 10),

              Expanded(
                child: Text(
                  'Tin không còn khả dụng',
                  style: TextStyle(
                    color: _navy,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          for (final item in unavailable)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 10,
                ),
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F1E9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.work_off_outlined,
                    color: Color(0xFFB38B52),
                    size: 23,
                  ),
                ),
                title: Text(
                  item.title,
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: const Padding(
                  padding: EdgeInsets.only(top: 5),
                  child: Text(
                    'Tin đã đóng, hết hạn hoặc không còn công khai.',
                    style: TextStyle(color: _muted, fontSize: 14, height: 1.5),
                  ),
                ),
                trailing: SavedJobButton(
                  controller: widget.controller,
                  jobId: item.jobId,
                ),
              ),
            ),
        ],

        _pagination(data.totalPages),
      ],
    );
  }

  // ======================================
  // NỘI DUNG TRANG
  // ======================================

  Widget _content() {
    return FutureBuilder<SavedJobsPageData>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return _loadingState();
        }

        if (snap.hasError) {
          return _errorState(snap.error);
        }

        final data = snap.data!;

        return _buildSavedJobs(data);
      },
    );
  }

  // ======================================
  // GIAO DIỆN CHÍNH
  // ======================================

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background,
      child: RefreshIndicator(
        onRefresh: _refresh,
        color: _iconColor,
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            _banner(),

            SalioContent(
              maxWidth: 1160,
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
              child: _content(),
            ),
          ],
        ),
      ),
    );
  }
}
