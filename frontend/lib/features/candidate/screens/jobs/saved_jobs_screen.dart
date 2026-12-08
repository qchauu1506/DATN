import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/job_model.dart';
import '../../data/saved_jobs_api.dart';
import '../../data/saved_jobs_controller.dart';
import '../../widgets/job_grid.dart';
import '../../widgets/saved_job_button.dart';

class SavedJobsScreen extends StatefulWidget {
  final SavedJobsController controller;
  final ValueChanged<JobModel> onOpen;
  const SavedJobsScreen({
    super.key,
    required this.controller,
    required this.onOpen,
  });
  @override
  State<SavedJobsScreen> createState() => _SavedJobsScreenState();
}

class _SavedJobsScreenState extends State<SavedJobsScreen> {
  late Future<SavedJobsPageData> _future;
  int _page = 1;
  late int _revision;
  int _request = 0;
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

  void _onChanged() {
    if (!mounted || _revision == widget.controller.revision) return;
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
      if (page != null) _page = page;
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
      /* FutureBuilder hiển thị lỗi */
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      title: const Text('Việc làm đã lưu'),
      actions: [
        IconButton(
          tooltip: 'Tải lại',
          onPressed: _refresh,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: _refresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(18),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1160),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: AppColors.lightBlue,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.bookmark_rounded,
                        size: 34,
                        color: AppColors.blue,
                      ),
                      SizedBox(width: 15),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Cơ hội dành cho bạn',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: AppColors.navy,
                              ),
                            ),
                            SizedBox(height: 6),
                            Text(
                              'Xem lại các công việc bạn quan tâm bất cứ lúc nào.',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                FutureBuilder<SavedJobsPageData>(
                  future: _future,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done)
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(35),
                          child: CircularProgressIndicator(),
                        ),
                      );
                    if (snap.hasError)
                      return Center(
                        child: Column(
                          children: [
                            Text(
                              snap.error.toString(),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton(
                              onPressed: _refresh,
                              child: const Text('Thử lại'),
                            ),
                          ],
                        ),
                      );
                    final data = snap.data!;
                    final jobs = data.items
                        .map((item) => item.job)
                        .whereType<JobModel>()
                        .toList();
                    final unavailable = data.items
                        .where((item) => item.job == null)
                        .toList();
                    if (data.total == 0)
                      return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(32),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.bookmark_border_rounded,
                              size: 52,
                              color: AppColors.muted,
                            ),
                            const SizedBox(height: 14),
                            const Text('Bạn chưa lưu việc làm nào.'),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: () => Navigator.of(context).pop(),
                              child: const Text('Quay lại khám phá'),
                            ),
                          ],
                        ),
                      );
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${data.total} việc làm đã lưu',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.navy,
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (jobs.isNotEmpty)
                          JobGrid(
                            jobs: jobs,
                            onOpen: widget.onOpen,
                            savedJobs: widget.controller,
                          ),
                        if (unavailable.isNotEmpty) ...[
                          const SizedBox(height: 22),
                          const Text(
                            'Tin không còn khả dụng',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.navy,
                            ),
                          ),
                          const SizedBox(height: 10),
                          for (final item in unavailable)
                            Card(
                              child: ListTile(
                                title: Text(item.title),
                                subtitle: const Text(
                                  'Tin đã đóng, hết hạn hoặc không còn công khai.',
                                ),
                                trailing: SavedJobButton(
                                  controller: widget.controller,
                                  jobId: item.jobId,
                                ),
                              ),
                            ),
                        ],
                        if (data.totalPages > 1)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                tooltip: 'Trang trước',
                                onPressed: _page > 1
                                    ? () => _reload(page: _page - 1)
                                    : null,
                                icon: const Icon(Icons.chevron_left),
                              ),
                              Text('Trang $_page/${data.totalPages}'),
                              IconButton(
                                tooltip: 'Trang sau',
                                onPressed: _page < data.totalPages
                                    ? () => _reload(page: _page + 1)
                                    : null,
                                icon: const Icon(Icons.chevron_right),
                              ),
                            ],
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
