import 'package:flutter/material.dart';
import '../../../../core/config/salio_assets.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../auth/data/auth_api.dart';
import '../../../candidate/data/job_api.dart';
import '../../../candidate/data/job_model.dart';
import '../../../candidate/screens/jobs/job_detail_screen.dart';
import '../../../candidate/screens/jobs/company_directory_screen.dart';
import '../../../candidate/widgets/job_grid.dart';

class RecruiterDiscoveryScreen extends StatefulWidget {
  final AuthSession session;
  const RecruiterDiscoveryScreen({super.key, required this.session});
  @override
  State<RecruiterDiscoveryScreen> createState() =>
      _RecruiterDiscoveryScreenState();
}

class _RecruiterDiscoveryScreenState extends State<RecruiterDiscoveryScreen> {
  final _api = JobApi();
  final _search = TextEditingController();
  late Future<JobPage> _future;
  int _page = 1;
  String _keyword = '';
  bool _companies = false;
  String _sort = 'newest';
  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<JobPage> _load() =>
      _api.getJobs(page: _page, limit: 12, keyword: _keyword, sort: _sort);
  void _find({int page = 1, bool useInput = true}) => setState(() {
    if (useInput) _keyword = _search.text.trim();
    _page = page;
    _future = _load();
  });
  void _open(String id) {
    JobDetailScreen.open(
      context,
      jobId: id,
      session: widget.session,
      canApply: false,
      onOpenCv: () {},
    );
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(18),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1160),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Việc làm'),
                  selected: !_companies,
                  onSelected: (_) => setState(() => _companies = false),
                ),
                ChoiceChip(
                  label: const Text('Công ty'),
                  selected: _companies,
                  onSelected: (_) => setState(() => _companies = true),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_companies)
              CompanyDirectoryScreen(onOpenJob: _open)
            else ...[
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _search,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _find(),
                      decoration: const InputDecoration(
                        hintText: 'Tên việc làm...',
                        prefixIcon: Icon(Icons.search),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () => _find(),
                    child: const Text('Tìm'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  for (final item in const [
                    ('newest', 'Mới nhất'),
                    ('salary_desc', 'Lương cao'),
                    ('salary_asc', 'Lương thấp'),
                    ('deadline', 'Sắp hết hạn'),
                  ])
                    ChoiceChip(
                      label: Text(item.$2),
                      selected: _sort == item.$1,
                      onSelected: (_) {
                        _sort = item.$1;
                        _find();
                      },
                    ),
                ],
              ),
              const SizedBox(height: 12),
              FutureBuilder<JobPage>(
                future: _future,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done)
                    return const Padding(
                      padding: EdgeInsets.all(30),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  if (snap.hasError)
                    return Column(
                      children: [
                        Text(snap.error.toString()),
                        TextButton(
                          onPressed: () => _find(page: _page, useInput: false),
                          child: const Text('Thử lại'),
                        ),
                      ],
                    );
                  final result = snap.data!;
                  if (result.jobs.isEmpty)
                    return const Text('Không tìm thấy việc làm.');
                  return Column(
                    children: [
                      JobGrid(
                        jobs: result.jobs,
                        onOpen: (job) => _open(job.id),
                      ),
                      if (result.totalPages > 1)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              onPressed: _page > 1
                                  ? () =>
                                        _find(page: _page - 1, useInput: false)
                                  : null,
                              icon: const Icon(Icons.chevron_left),
                            ),
                            Text('Trang $_page/${result.totalPages}'),
                            IconButton(
                              onPressed: _page < result.totalPages
                                  ? () =>
                                        _find(page: _page + 1, useInput: false)
                                  : null,
                              icon: const Icon(Icons.chevron_right),
                            ),
                          ],
                        ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
