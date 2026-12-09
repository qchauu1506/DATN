import 'package:flutter/material.dart';
import '../../../../core/config/salio_assets.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/role_top_nav.dart';
import '../../../auth/data/auth_api.dart';
import '../../../candidate/data/job_api.dart';
import '../../../candidate/data/job_model.dart';
import '../../../candidate/screens/jobs/job_detail_screen.dart';
import '../../../candidate/screens/jobs/company_directory_screen.dart';
import '../../../candidate/widgets/job_grid.dart';
import '../../widgets/recruiter_page_banner.dart';

class RecruiterDiscoveryScreen extends StatefulWidget {
  final AuthSession session;
  const RecruiterDiscoveryScreen({super.key, required this.session});
  @override
  State<RecruiterDiscoveryScreen> createState() => _RecruiterDiscoveryScreenState();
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
  void initState() { super.initState(); _future = _load(); }
  @override
  void dispose() { _search.dispose(); super.dispose(); }
  Future<JobPage> _load() => _api.getJobs(page: _page, limit: 12, keyword: _keyword, sort: _sort);
  void _find({int page = 1, bool useInput = true}) => setState(() {
    if (useInput) _keyword = _search.text.trim();
    _page = page;
    _future = _load();
  });
  void _open(String id) {
    JobDetailScreen.open(context, jobId: id, session: widget.session, canApply: false, onOpenCv: () {});
  }
  Widget _centered(Widget child) => Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1160), child: SizedBox(width: double.infinity, child: child))));
  Widget _switcher() => Wrap(spacing: 8, runSpacing: 8, children: [
    ChoiceChip(avatar: const Icon(Icons.work_outline_rounded, size: 17), label: const Text('Việc làm'), selected: !_companies, onSelected: (_) => setState(() => _companies = false)),
    ChoiceChip(avatar: const Icon(Icons.apartment_outlined, size: 17), label: const Text('Công ty'), selected: _companies, onSelected: (_) => setState(() => _companies = true)),
  ]);
  Widget _banner() => RecruiterPageBanner(
    eyebrow: _companies ? 'SALIO  /  DANH BẠ DOANH NGHIỆP' : 'SALIO  /  KHÁM PHÁ THỊ TRƯỜNG',
    title: _companies ? 'Khám phá công ty' : 'Khám phá việc làm',
    subtitle: _companies
        ? 'Tìm hiểu doanh nghiệp và những cơ hội nghề nghiệp đang mở.'
        : 'Tham khảo các vị trí đang tuyển và tìm hiểu doanh nghiệp trên Salio.',
    imagePath: _companies ? SalioAssets.companies : SalioAssets.recruiter,
    mobileMinHeight: 185,
    mobileTitleSize: 24,
  );
  Widget _jobs() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.white, border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(18)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Tìm việc làm trên thị trường', style: TextStyle(color: AppColors.navy, fontWeight: FontWeight.w800, fontSize: 17)), const SizedBox(height: 12),
      Row(children: [Expanded(child: TextField(controller: _search, textInputAction: TextInputAction.search, onSubmitted: (_) => _find(), decoration: const InputDecoration(hintText: 'Tên việc làm...', prefixIcon: Icon(Icons.search)))), const SizedBox(width: 8), FilledButton(onPressed: () => _find(), child: const Text('Tìm'))]),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [for (final item in const [('newest', 'Mới nhất'), ('salary_desc', 'Lương cao'), ('salary_asc', 'Lương thấp'), ('deadline', 'Sắp hết hạn')]) ChoiceChip(label: Text(item.$2), selected: _sort == item.$1, onSelected: (_) { _sort = item.$1; _find(); })]),
    ])),
    const SizedBox(height: 20),
    FutureBuilder<JobPage>(future: _future, builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) return const Center(child: Padding(padding: EdgeInsets.all(30), child: CircularProgressIndicator()));
      if (snap.hasError) return Column(children: [Text(snap.error.toString()), TextButton(onPressed: () => _find(page: _page, useInput: false), child: const Text('Thử lại'))]);
      final result = snap.data!;
      if (result.jobs.isEmpty) return const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Không tìm thấy việc làm.')));
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [const Expanded(child: Text('Việc làm đang tuyển', style: TextStyle(color: AppColors.navy, fontSize: 21, fontWeight: FontWeight.w800))), IconButton(tooltip: 'Làm mới', onPressed: () => _find(page: _page, useInput: false), icon: const Icon(Icons.refresh_rounded))]),
        const SizedBox(height: 12),
        JobGrid(jobs: result.jobs, onOpen: (job) => _open(job.id)),
        if (result.totalPages > 1) Row(mainAxisAlignment: MainAxisAlignment.center, children: [IconButton(onPressed: _page > 1 ? () => _find(page: _page - 1, useInput: false) : null, icon: const Icon(Icons.chevron_left)), Text('Trang $_page/${result.totalPages}'), IconButton(onPressed: _page < result.totalPages ? () => _find(page: _page + 1, useInput: false) : null, icon: const Icon(Icons.chevron_right))]),
      ]);
    }),
  ]);
  @override
  Widget build(BuildContext context) {
    final wide = RoleTopNav.useTopNav(context);
    return SingleChildScrollView(padding: EdgeInsets.only(top: wide ? 0 : 16, bottom: 30), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: EdgeInsets.symmetric(horizontal: wide ? 0 : 18), child: _banner()), const SizedBox(height: 18),
      _centered(_switcher()), const SizedBox(height: 16),
      if (_companies) _centered(CompanyDirectoryScreen(onOpenJob: _open, showBanner: false))
      else _centered(_jobs()),
    ]));
  }
}
