import 'package:flutter/material.dart';
import '../../../core/widgets/salio_about_screen.dart';
import '../../../core/widgets/salio_banner.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../core/widgets/role_bottom_nav.dart';
import '../../../core/widgets/role_top_nav.dart';
import '../../../core/widgets/account_avatar.dart';

import '../../auth/data/auth_api.dart';

import '../data/job_api.dart';
import '../data/job_model.dart';
import '../data/saved_jobs_controller.dart';
import 'jobs/saved_jobs_screen.dart';
import '../widgets/job_grid.dart';
import '../../../core/config/salio_assets.dart';
import 'jobs/company_directory_screen.dart';
import '../widgets/career_promo_banner.dart';
import 'jobs/job_detail_screen.dart';
import 'profile/candidate_profile_screen.dart';
import 'applications/candidate_applications_screen.dart';
import 'interviews/candidate_interviews_screen.dart';

import '../../shared/ai/chatbot_widget.dart';

// ======================================
// CANDIDATE HOME
// ======================================

class CandidateHomeScreen extends StatefulWidget {
  final AuthSession session;
  final VoidCallback onLogout;

  const CandidateHomeScreen({
    super.key,
    required this.session,
    required this.onLogout,
  });

  @override
  State<CandidateHomeScreen> createState() => _CandidateHomeScreenState();
}

class _CandidateHomeScreenState extends State<CandidateHomeScreen> {
  final JobApi _jobApi = JobApi();
  late final SavedJobsController _savedJobs;
  final _contentNavigator = GlobalKey<NavigatorState>();
  bool _savedRouteOpen = false;

  void _closeChildPages() {
    _contentNavigator.currentState?.popUntil((route) => route.isFirst);
  }

  void _openCvTab() {
    if (!mounted) return;
    _closeChildPages();
    setState(() {
      _tabIndex = 3;
      _selectedJobId = null;
      _openCvDirectly = true;
    });
  }

  final _keywordController = TextEditingController();
  final _locationController = TextEditingController();
  final _keywordFocus = FocusNode();

  int _tabIndex = 0;
  String? _selectedJobId;

  // Khi bấm "Quản lý CV" từ trang ứng tuyển,
  // tự mở đúng mục CV trong trang Cá nhân.
  bool _openCvDirectly = false;

  List<JobModel> _jobs = [];

  bool _loading = true;
  static const int _pageSize = 12;
  String _appliedKeyword = '';
  String _appliedLocation = '';
  int? _failedPage;

  String? _error;

  int _page = 1;
  int _totalPages = 1;
  int _totalJobs = 0;

  String? _workplaceType;
  String? _employmentType;
  String? _salaryRange;
  String _salaryType = 'all';
  String _sort = 'newest';
  bool _includeNegotiable = false;
  final _jobSectionKey = GlobalKey();
  late Future<JobPage> _highSalaryFuture;

  static const _salaryBounds = <String, (int?, int?)>{
    'under10': (null, 9999999),
    '10-15': (10000000, 15000000),
    '15-20': (15000000, 20000000),
    '20-30': (20000000, 30000000),
    '30-50': (30000000, 50000000),
    '50plus': (50000000, null),
    '20plus': (20000000, null),
  };

  static const _salaryOptions = [
    _FilterOption(null, 'Tất cả'),
    _FilterOption('under10', 'Dưới 10 triệu'),
    _FilterOption('10-15', '10–15 triệu'),
    _FilterOption('15-20', '15–20 triệu'),
    _FilterOption('20-30', '20–30 triệu'),
    _FilterOption('30-50', '30–50 triệu'),
    _FilterOption('50plus', 'Từ 50 triệu'),
    _FilterOption('20plus', 'Từ 20 triệu'),
  ];

  static const _sortOptions = [
    _FilterOption('newest', 'Mới nhất'),
    _FilterOption('salary_desc', 'Lương cao trước'),
    _FilterOption('salary_asc', 'Lương thấp trước'),
    _FilterOption('deadline', 'Sắp hết hạn'),
  ];

  String get _salaryRangeLabel => _salaryOptions
      .firstWhere(
        (item) => item.value == _salaryRange,
        orElse: () => _salaryOptions.first,
      )
      .label;

  void _resetSalaryFilters() {
    _salaryRange = null;
    _salaryType = 'all';
    _sort = 'newest';
    _includeNegotiable = false;
  }

  Future<JobPage> _getHighSalaryJobs() =>
      _jobApi.getJobs(limit: 6, salaryType: 'disclosed', sort: 'salary_desc');

  Future<void> _refreshDiscovery() async {
    setState(() => _highSalaryFuture = _getHighSalaryJobs());
    await Future.wait([_loadJobs(), _savedJobs.refresh()]);
  }

  void _scrollToResults() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final target = _jobSectionKey.currentContext;
      if (target != null) {
        Scrollable.ensureVisible(
          target,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 350),
          alignment: 0.02,
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  void _showPromotedJobs({required bool highSalary, bool threshold = false}) {
    FocusScope.of(context).unfocus();
    _keywordController.clear();
    _locationController.clear();
    setState(() {
      _workplaceType = null;
      _employmentType = null;
      _resetSalaryFilters();
      _tabIndex = 0;
      _selectedJobId = null;
      if (highSalary) {
        _salaryRange = threshold ? '20plus' : null;
        _salaryType = 'disclosed';
        _sort = 'salary_desc';
      }
    });
    _loadJobs();
    _scrollToResults();
  }

  // Tránh phản hồi API cũ ghi đè
  // lên kết quả của bộ lọc mới.
  int _requestVersion = 0;

  static const _tabs = [
    RoleTab(
      label: 'Khám phá',
      icon: Icons.explore_outlined,
      selectedIcon: Icons.explore_rounded,
    ),
    RoleTab(
      label: 'Ứng tuyển',
      icon: Icons.send_outlined,
      selectedIcon: Icons.send_rounded,
    ),
    RoleTab(
      label: 'Lịch hẹn',
      icon: Icons.calendar_month_outlined,
      selectedIcon: Icons.calendar_month_rounded,
    ),
    RoleTab(
      label: 'Cá nhân',
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
    ),
    RoleTab(
      label: 'Công ty',
      icon: Icons.apartment_outlined,
      selectedIcon: Icons.apartment_rounded,
    ),
    RoleTab(
      label: 'Về Salio',
      icon: Icons.info_outline_rounded,
      selectedIcon: Icons.info_rounded,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _savedJobs = SavedJobsController(widget.session.accessToken)..refresh();
    _highSalaryFuture = _getHighSalaryJobs();
    _loadJobs();
  }

  @override
  void dispose() {
    _requestVersion++;
    _savedJobs.dispose();
    _keywordController.dispose();
    _locationController.dispose();
    _keywordFocus.dispose();
    super.dispose();
  }

  // ======================================
  // TẢI DANH SÁCH TỪ BACKEND
  // ======================================

  Future<void> _loadJobs({int? page}) async {
    if (!mounted) return;
    // Tìm kiếm mới áp dụng nội dung ô nhập và quay về trang 1.
    // Chuyển trang dùng từ khóa đã áp dụng, không dùng chữ đang gõ dở.
    if (page == null) {
      _appliedKeyword = _keywordController.text.trim();
      _appliedLocation = _locationController.text.trim();
    }
    final currentRequest = ++_requestVersion;
    final nextPage = page ?? 1;
    final keyword = _appliedKeyword;
    final location = _appliedLocation;
    final workplace = _workplaceType;
    final employment = _employmentType;
    final bounds = _salaryBounds[_salaryRange];
    final salaryType = _salaryType;
    final includeNegotiable = _includeNegotiable;
    final sort = _sort;

    setState(() {
      _loading = true;
      _error = null;
      _failedPage = null;
      _jobs = [];
      if (page == null) {
        _page = 1;
        _totalPages = 1;
        _totalJobs = 0;
      }
    });

    Future<JobPage> fetch(int requestedPage) => _jobApi.getJobs(
      page: requestedPage,
      limit: _pageSize,
      keyword: keyword,
      location: location,
      workplaceType: workplace,
      employmentType: employment,
      minSalary: bounds?.$1,
      maxSalary: bounds?.$2,
      salaryType: salaryType,
      includeNegotiable: includeNegotiable,
      sort: sort,
    );

    try {
      var result = await fetch(nextPage);
      if (!mounted || currentRequest != _requestVersion) return;
      // Tin có thể hết hạn hoặc bị gỡ trong lúc chuyển trang.
      final lastPage = result.totalPages < 1 ? 1 : result.totalPages;
      if (nextPage > lastPage) {
        result = await fetch(lastPage);
      }
      if (!mounted || currentRequest != _requestVersion) return;
      setState(() {
        _jobs = result.jobs;
        _page = result.page;
        _totalPages = result.totalPages;
        _totalJobs = result.total;
      });
    } catch (error) {
      if (!mounted || currentRequest != _requestVersion) return;
      setState(() {
        _failedPage = nextPage;
        _error = error is JobApiException
            ? error.message
            : 'Không thể tải việc làm.';
      });
    } finally {
      if (mounted && currentRequest == _requestVersion) {
        setState(() => _loading = false);
        if (page != null && _tabIndex == 0 && _selectedJobId == null) {
          _scrollToResults();
        }
      }
    }
  }

  void _goToPage(int page) {
    if (_loading || page == _page || page < 1 || page > _totalPages) return;
    FocusScope.of(context).unfocus();
    _loadJobs(page: page);
  }

  // ======================================
  // CHUYỂN TAB
  // ======================================

  void _selectTab(int index) {
    FocusScope.of(context).unfocus();
    _closeChildPages();

    setState(() {
      _tabIndex = index;
      _selectedJobId = null;
      _openCvDirectly = false;
    });
  }

  // ======================================
  // TÌM NHANH
  // ======================================

  void _quickSearch(String keyword) {
    _keywordController.text = keyword;
    _locationController.clear();

    setState(() {
      _workplaceType = null;
      _employmentType = null;
      _resetSalaryFilters();
      _selectedJobId = null;
      _tabIndex = 0;
    });

    _loadJobs();
    _scrollToResults();
  }

  void _clearSearch() {
    _keywordController.clear();
    _locationController.clear();

    setState(() {
      _workplaceType = null;
      _employmentType = null;
      _resetSalaryFilters();
    });

    _loadJobs();
  }

  // ======================================
  // BOTTOM SHEET BỘ LỌC
  // ======================================

  Future<void> _openFilters() async {
    String? workplace = _workplaceType;
    String? employment = _employmentType;
    String? salaryRange = _salaryRange;
    String salaryType = _salaryType;
    String sort = _sort;
    bool includeNegotiable = _includeNegotiable;

    final result = await showModalBottomSheet<_FilterResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.tune_rounded,
                                color: AppColors.blue,
                              ),
                              const SizedBox(width: 9),
                              const Expanded(
                                child: Text(
                                  'Bộ lọc công việc',
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.navy,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: () {
                                  Navigator.pop(sheetContext);
                                },
                                icon: const Icon(Icons.close_rounded),
                              ),
                            ],
                          ),

                          const SizedBox(height: 7),

                          const Text(
                            'Chọn điều kiện phù hợp '
                            'với nhu cầu của bạn.',
                            style: TextStyle(color: AppColors.muted),
                          ),

                          const SizedBox(height: 27),

                          const Text(
                            'Hình thức làm việc',
                            style: TextStyle(
                              color: AppColors.navy,
                              fontWeight: FontWeight.w800,
                            ),
                          ),

                          const SizedBox(height: 12),

                          _filterOptions(
                            selected: workplace,
                            options: const [
                              _FilterOption(null, 'Tất cả'),
                              _FilterOption('onsite', 'Văn phòng'),
                              _FilterOption('hybrid', 'Linh hoạt'),
                              _FilterOption('remote', 'Từ xa'),
                            ],
                            onChange: (value) {
                              setSheetState(() {
                                workplace = value;
                              });
                            },
                          ),

                          const SizedBox(height: 27),

                          const Text(
                            'Loại hình tuyển dụng',
                            style: TextStyle(
                              color: AppColors.navy,
                              fontWeight: FontWeight.w800,
                            ),
                          ),

                          const SizedBox(height: 12),

                          _filterOptions(
                            selected: employment,
                            options: const [
                              _FilterOption(null, 'Tất cả'),
                              _FilterOption('full_time', 'Toàn thời gian'),
                              _FilterOption('part_time', 'Bán thời gian'),
                              _FilterOption('internship', 'Thực tập'),
                              _FilterOption('contract', 'Hợp đồng'),
                            ],
                            onChange: (value) {
                              setSheetState(() {
                                employment = value;
                              });
                            },
                          ),

                          const SizedBox(height: 27),
                          const Text(
                            'Mức lương mong muốn (VNĐ)',
                            style: TextStyle(
                              color: AppColors.navy,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _filterOptions(
                            selected: salaryType,
                            options: const [
                              _FilterOption('all', 'Tất cả'),
                              _FilterOption('disclosed', 'Có công bố lương'),
                              _FilterOption('negotiable', 'Thỏa thuận'),
                            ],
                            onChange: (value) => setSheetState(() {
                              salaryType = value ?? 'all';
                              if (salaryType == 'negotiable') {
                                salaryRange = null;
                              }
                              if (salaryType != 'all') {
                                includeNegotiable = false;
                              }
                            }),
                          ),
                          if (salaryType != 'negotiable') ...[
                            const SizedBox(height: 12),
                            _filterOptions(
                              selected: salaryRange,
                              options: _salaryOptions,
                              onChange: (value) => setSheetState(() {
                                salaryRange = value;
                                if (value == null) includeNegotiable = false;
                              }),
                            ),
                            if (salaryType == 'all' && salaryRange != null)
                              CheckboxListTile(
                                contentPadding: EdgeInsets.zero,
                                value: includeNegotiable,
                                onChanged: (value) => setSheetState(
                                  () => includeNegotiable = value ?? false,
                                ),
                                title: const Text(
                                  'Bao gồm lương thỏa thuận',
                                  style: TextStyle(fontSize: 13),
                                ),
                              ),
                            const SizedBox(height: 8),
                            const Text(
                              'Kết quả bao gồm tin có khoảng lương giao với khoảng bạn chọn.',
                              style: TextStyle(
                                color: AppColors.muted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                          const SizedBox(height: 24),
                          const Text(
                            'Sắp xếp',
                            style: TextStyle(
                              color: AppColors.navy,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _filterOptions(
                            selected: sort,
                            options: _sortOptions,
                            onChange: (value) =>
                                setSheetState(() => sort = value ?? 'newest'),
                          ),
                          const SizedBox(height: 30),

                          Row(
                            children: [
                              TextButton(
                                onPressed: () {
                                  setSheetState(() {
                                    workplace = null;
                                    employment = null;
                                    salaryRange = null;
                                    salaryType = 'all';
                                    sort = 'newest';
                                    includeNegotiable = false;
                                  });
                                },
                                child: const Text('Xóa bộ lọc'),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: FilledButton.icon(
                                  onPressed: () {
                                    Navigator.pop(
                                      sheetContext,
                                      _FilterResult(
                                        workplace,
                                        employment,
                                        salaryRange,
                                        salaryType,
                                        sort,
                                        includeNegotiable,
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.check_rounded),
                                  label: const Text('Áp dụng'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (!mounted || result == null) return;

    setState(() {
      _workplaceType = result.workplace;
      _employmentType = result.employment;
      _salaryRange = result.salaryRange;
      _salaryType = result.salaryType;
      _sort = result.sort;
      _includeNegotiable = result.includeNegotiable;
    });

    _loadJobs();
  }

  Widget _filterOptions({
    required String? selected,
    required List<_FilterOption> options,
    required ValueChanged<String?> onChange,
  }) {
    return Wrap(
      spacing: 9,
      runSpacing: 9,
      children: options.map((option) {
        return ChoiceChip(
          label: Text(option.label),
          selected: selected == option.value,
          onSelected: (_) {
            onChange(option.value);
          },
          selectedColor: AppColors.lightBlue,
          backgroundColor: Colors.white,
          side: const BorderSide(color: AppColors.border),
        );
      }).toList(),
    );
  }

  // Route con: navbar của Candidate luôn nằm ngoài Navigator này.

  Future<void> _openSavedJobs() async {
    final navigator = _contentNavigator.currentState;

    if (navigator == null || !mounted) return;

    // Chuyển trạng thái thanh điều hướng sang Cá nhân.
    setState(() {
      _tabIndex = 3;
      _selectedJobId = null;
      _openCvDirectly = false;
    });

    if (_savedRouteOpen) {
      navigator.popUntil(
        (route) => route.settings.name == 'candidate/saved' || route.isFirst,
      );
      return;
    }

    _savedRouteOpen = true;

    try {
      await navigator.push(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: 'candidate/saved'),
          builder: (savedContext) => SavedJobsScreen(
            controller: _savedJobs,
            onBackToDiscovery: () => _selectTab(0),
            onOpen: (job) => JobDetailScreen.open(
              savedContext,
              jobId: job.id,
              session: widget.session,
              canApply: true,
              savedJobs: _savedJobs,
              onOpenCv: _openCvTab,
            ),
          ),
        ),
      );
    } finally {
      _savedRouteOpen = false;
    }

    if (mounted) {
      await _savedJobs.refresh();
    }
  }

  // ======================================
  // GIAO DIỆN CHÍNH
  // ======================================

  @override
  Widget build(BuildContext context) {
    final wideNav = RoleTopNav.useTopNav(context);
    // Công ty đứng cạnh Khám phá; giữ nguyên index nội bộ các tab cũ.
    const navOrder = [0, 4, 1, 2, 3, 5];
    final visibleTabs = navOrder.map((i) => _tabs[i]).toList();
    return Scaffold(
      appBar: wideNav
          ? RoleTopNav(
              index: navOrder.indexOf(_tabIndex),
              color: AppColors.blue,
              tabs: visibleTabs,
              onSelected: (index) => _selectTab(navOrder[index]),
              roleLabel: 'Ứng viên',
              accountName: widget.session.fullName,
              onLogout: widget.onLogout,
              avatar: AccountAvatar(
                accessToken: widget.session.accessToken,
                fullName: widget.session.fullName,
                radius: 18,
              ),
              actions: [_savedShortcut(compact: true)],
            )
          : null,
      bottomNavigationBar: wideNav
          ? null
          : SalioAboutBottomNav(
              index: navOrder.indexOf(_tabIndex),
              color: AppColors.blue,
              tabs: visibleTabs,
              onSelected: (index) => _selectTab(navOrder[index]),
            ),
      body: SafeArea(
        child: NavigatorPopHandler<Object?>(
          onPopWithResult: (result) {
            final nav = _contentNavigator.currentState;
            if (nav != null && nav.canPop()) nav.pop(result);
          },
          child: Navigator(
            key: _contentNavigator,
            onDidRemovePage: (_) {},
            pages: [
              MaterialPage<Object?>(
                key: const ValueKey('candidate-root'),
                child: Builder(
                  builder: (pageContext) => AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    switchInCurve: Curves.easeOutCubic,
                    layoutBuilder: (current, previous) =>
                        current ?? const SizedBox.shrink(),
                    child: KeyedSubtree(
                      key: ValueKey(
                        '${_tabIndex}_${_selectedJobId ?? 'list'}_$_openCvDirectly',
                      ),
                      child: _buildCurrentPage(pageContext),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: ChatbotWidget(
        token: widget.session.accessToken,
        role: 'candidate',
        onOpenJob: (jobId) {
          return JobDetailScreen.open(
            context,
            jobId: jobId,
            session: widget.session,
            canApply: true,
            savedJobs: _savedJobs,
            onOpenCv: _openCvTab,
          );
        },
      ),

      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }

  Widget _buildCurrentPage(BuildContext pageContext) {
    switch (_tabIndex) {
      case 0:
        if (_selectedJobId != null) {
          return JobDetailScreen(
            jobId: _selectedJobId!,
            session: widget.session,
            savedJobs: _savedJobs,
            onBack: () {
              setState(() {
                _selectedJobId = null;
              });
            },
            onOpenCv: _openCvTab,
          );
        }

        return _discoveryPage();

      case 1:
        return CandidateApplicationsScreen(
          accessToken: widget.session.accessToken,
          onReapply: (jobId) {
            setState(() {
              _tabIndex = 0;
              _selectedJobId = jobId;
            });
          },
        );

      case 2:
        return CandidateInterviewsScreen(
          accessToken: widget.session.accessToken,
        );

      case 4:
        final wide = RoleTopNav.useTopNav(pageContext);
        return SingleChildScrollView(
          padding: wide ? EdgeInsets.zero : const EdgeInsets.all(18),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: wide ? double.infinity : 1160,
              ),
              child: CompanyDirectoryScreen(
                fullWidth: wide,
                candidateToken: widget.session.accessToken,
                savedJobs: _savedJobs,
                onOpenJob: (id) => JobDetailScreen.open(
                  pageContext,
                  jobId: id,
                  session: widget.session,
                  canApply: true,
                  savedJobs: _savedJobs,
                  onOpenCv: _openCvTab,
                ),
              ),
            ),
          ),
        );
      case 5:
        return SalioAboutScreen(
          role: SalioAboutRole.candidate,
          onPrimary: () => _selectTab(0),
          onSecondary: () => _selectTab(4),
        );
      default:
        return _profilePage();
    }
  }

  // ======================================
  // TRANG KHÁM PHÁ
  // ======================================

  Widget _discoveryPage() {
    final desktop = RoleTopNav.useTopNav(context);
    return RefreshIndicator(
      onRefresh: _refreshDiscovery,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: desktop
            ? EdgeInsets.zero
            : const EdgeInsets.fromLTRB(18, 20, 18, 35),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!desktop) ...[
              RoleHeader(
                title: 'Salio',
                subtitle: 'Khám phá cơ hội nghề nghiệp',
                accent: AppColors.blue,
                onLogout: widget.onLogout,
              ),
              const SizedBox(height: 22),
            ],
            Entrance(
              child: CareerPromoBanner(
                edgeToEdge: desktop,
                welcomeBanner: _hero(desktop),
                height: desktop ? 340 : 310,
                onHighSalary: () =>
                    _showPromotedJobs(highSalary: true, threshold: true),
                onNewest: () => _showPromotedJobs(highSalary: false),
                onOpenCv: _openCvTab,
              ),
            ),
            Padding(
              padding: desktop
                  ? const EdgeInsets.fromLTRB(24, 18, 24, 35)
                  : const EdgeInsets.only(top: 23),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1160),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth >= 820;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _highSalarySection(wide),
                          const SizedBox(height: 29),
                          _quickKeywords(),
                          const SizedBox(height: 30),
                          _featureStrip(wide),
                          const SizedBox(height: 24),
                          _searchPanel(wide),
                          const SizedBox(height: 30),
                          KeyedSubtree(
                            key: _jobSectionKey,
                            child: _jobSection(wide),
                          ),
                          const SizedBox(height: 25),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ======================================
  // BANNER ẢNH
  // ======================================

  Widget _hero(bool wide) {
    final name = widget.session.fullName.trim();

    final firstName = name.isEmpty ? 'bạn' : name.split(' ').last;

    return ClipRRect(
      borderRadius: BorderRadius.circular(wide ? 0 : 30),
      child: SizedBox(
        height: wide ? 340 : 310,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              SalioAssets.welcome,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) {
                return Container(
                  color: const Color(0xFF326CC8),
                  child: const Icon(
                    Icons.workspaces_rounded,
                    color: Colors.white24,
                    size: 150,
                  ),
                );
              },
            ),

            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    const Color(0xFF102E59).withValues(alpha: 0.93),
                    const Color(0xFF153C72).withValues(alpha: 0.75),
                    const Color(0xFF102E59).withValues(alpha: 0.30),
                  ],
                ),
              ),
            ),

            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: wide
                    ? SalioBanner.webInset(MediaQuery.sizeOf(context).width)
                    : 23,
                vertical: wide ? 28 : 23,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: wide ? 780 : 540),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'CHÀO MỪNG TRỞ LẠI, '
                        '${firstName.toUpperCase()}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: const Color(0xFFBCE6FF),
                          fontSize: wide ? 14 : 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),

                      const SizedBox(height: 16),

                      Text(
                        'Tìm việc đúng ý,\n'
                        'bắt đầu tương lai.',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: wide
                              ? SalioBanner.webTitle(
                                  MediaQuery.sizeOf(context).width,
                                )
                              : 29,
                          height: 1.22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),

                      const SizedBox(height: 14),

                      Text(
                        'Khám phá những công việc '
                        'đang tuyển và tìm cơ hội '
                        'phù hợp với bạn trên Salio.',
                        style: TextStyle(
                          color: const Color(0xFFE1EFFF),
                          fontSize: wide ? 17 : 13,
                          height: 1.65,
                        ),
                      ),

                      const SizedBox(height: 20),

                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.blueDark,
                        ),
                        onPressed: () {
                          _keywordFocus.requestFocus();
                          final target = _keywordFocus.context;
                          if (target != null) {
                            Scrollable.ensureVisible(
                              target,
                              duration: const Duration(milliseconds: 300),
                            );
                          }
                        },
                        icon: const Icon(Icons.search_rounded),
                        label: const Text('Bắt đầu tìm kiếm'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ======================================
  // THANH TÌM KIẾM
  // ======================================

  Widget _searchPanel(bool wide) {
    final keyword = TextField(
      controller: _keywordController,
      focusNode: _keywordFocus,
      textInputAction: TextInputAction.search,
      onSubmitted: (_) => _loadJobs(),
      decoration: const InputDecoration(
        hintText: 'Tên công việc hoặc từ khóa...',
        prefixIcon: Icon(Icons.search_rounded, color: AppColors.blue),
      ),
    );

    final location = TextField(
      controller: _locationController,
      textInputAction: TextInputAction.search,
      onSubmitted: (_) => _loadJobs(),
      decoration: const InputDecoration(
        hintText: 'Địa điểm làm việc...',
        prefixIcon: Icon(Icons.location_on_outlined, color: AppColors.blue),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.blue.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 13),
            child: Text(
              'Bạn đang tìm công việc nào?',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.navy,
              ),
            ),
          ),

          if (wide)
            Row(
              children: [
                Expanded(flex: 3, child: keyword),
                const SizedBox(width: 10),
                Expanded(flex: 2, child: location),
                const SizedBox(width: 10),
                _searchButton(),
                const SizedBox(width: 8),
                _filterButton(),
              ],
            )
          else
            Column(
              children: [
                keyword,
                const SizedBox(height: 10),
                location,
                const SizedBox(height: 11),
                Row(
                  children: [
                    Expanded(child: _searchButton(expanded: true)),
                    const SizedBox(width: 10),
                    _filterButton(),
                  ],
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _searchButton({bool expanded = false}) {
    return SizedBox(
      height: 52,
      width: expanded ? null : 122,
      child: FilledButton.icon(
        onPressed: () => _loadJobs(),
        icon: const Icon(Icons.search_rounded, size: 19),
        label: const Text('Tìm việc'),
      ),
    );
  }

  Widget _filterButton() {
    final hasFilters =
        _workplaceType != null ||
        _employmentType != null ||
        _salaryRange != null ||
        _salaryType != 'all' ||
        _sort != 'newest';

    return Stack(
      clipBehavior: Clip.none,
      children: [
        SizedBox(
          height: 52,
          width: 53,
          child: OutlinedButton(
            onPressed: _openFilters,
            style: OutlinedButton.styleFrom(
              padding: EdgeInsets.zero,
              side: const BorderSide(color: AppColors.border),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
            child: const Icon(Icons.tune_rounded, color: AppColors.blue),
          ),
        ),
        if (hasFilters)
          const Positioned(
            top: -3,
            right: -3,
            child: CircleAvatar(radius: 5, backgroundColor: Color(0xFF2AB99A)),
          ),
      ],
    );
  }

  Widget _highSalarySection(bool wide) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.trending_up_rounded, color: AppColors.green),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Việc làm lương cao',
                style: TextStyle(
                  color: AppColors.navy,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            TextButton(
              onPressed: () => _showPromotedJobs(highSalary: true),
              child: const Text('Xem tất cả'),
            ),
          ],
        ),
        const Text(
          'Xếp theo mức lương công bố, chỉ gồm tin còn hạn.',
          style: TextStyle(color: AppColors.muted, fontSize: 12),
        ),
        const SizedBox(height: 12),
        FutureBuilder<JobPage>(
          future: _highSalaryFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const LinearProgressIndicator();
            }
            if (snapshot.hasError) {
              return OutlinedButton.icon(
                onPressed: () =>
                    setState(() => _highSalaryFuture = _getHighSalaryJobs()),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Tải lại đề xuất lương cao'),
              );
            }
            final jobs = snapshot.data?.jobs ?? <JobModel>[];
            if (jobs.isEmpty) {
              return const Text(
                'Hiện chưa có tin công bố mức lương.',
                style: TextStyle(color: AppColors.muted),
              );
            }
            return JobGrid(
              jobs: jobs,
              savedJobs: _savedJobs,
              onOpen: (job) => setState(() => _selectedJobId = job.id),
            );
          },
        ),
      ],
    );
  }

  // ======================================
  // TỪ KHÓA GỢI Ý
  // ======================================

  Widget _quickKeywords() {
    const keywords = ['Flutter', 'Thiết kế', 'Marketing', 'Kế toán', 'Nhân sự'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.bolt_rounded, color: Color(0xFFF2A44E), size: 20),
            SizedBox(width: 7),
            Text(
              'Tìm nhanh theo từ khóa',
              style: TextStyle(
                color: AppColors.navy,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
          ],
        ),
        const SizedBox(height: 11),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: keywords.map((keyword) {
              return Padding(
                padding: const EdgeInsets.only(right: 9),
                child: ActionChip(
                  label: Text(keyword),
                  avatar: const Icon(
                    Icons.arrow_outward_rounded,
                    color: AppColors.blue,
                    size: 16,
                  ),
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: AppColors.border),
                  onPressed: () {
                    _quickSearch(keyword);
                  },
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  // ======================================
  // CÁC LỐI TẮT NHIỀU BỐ CỤC
  // ======================================

  Widget _featureStrip(bool wide) {
    final items = [
      _FeatureInfo(
        'Hồ sơ cá nhân',
        'Chuẩn bị CV của bạn',
        Icons.description_outlined,
        const Color(0xFFE9F1FF),
        AppColors.blueDark,
        3,
      ),
      _FeatureInfo(
        'Đơn ứng tuyển',
        'Theo dõi tiến trình',
        Icons.send_rounded,
        const Color(0xFFE7F7F1),
        const Color(0xFF248F79),
        1,
      ),
      _FeatureInfo(
        'Lịch phỏng vấn',
        'Quản lý cuộc hẹn',
        Icons.event_available_rounded,
        const Color(0xFFF1ECFC),
        const Color(0xFF8268BD),
        2,
      ),
    ];

    if (wide) {
      return Row(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 12),
            Expanded(child: _featureTile(items[i])),
          ],
        ],
      );
    }

    return SizedBox(
      height: 115,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 11),
        itemBuilder: (context, index) {
          return SizedBox(width: 235, child: _featureTile(items[index]));
        },
      ),
    );
  }

  Widget _featureTile(_FeatureInfo info) {
    return Material(
      color: info.background,
      borderRadius: BorderRadius.circular(19),
      child: InkWell(
        borderRadius: BorderRadius.circular(19),
        onTap: () => _selectTab(info.tab),
        child: Padding(
          padding: const EdgeInsets.all(17),
          child: Row(
            children: [
              Icon(info.icon, color: info.foreground, size: 30),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      info.title,
                      maxLines: 2,
                      style: const TextStyle(
                        color: AppColors.navy,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      info.subtitle,
                      maxLines: 2,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ======================================
  // KHU VỰC DANH SÁCH VIỆC LÀM
  // ======================================
  Widget _savedShortcut({bool compact = false}) => ListenableBuilder(
    listenable: _savedJobs,
    builder: (context, _) {
      final count = _savedJobs.ready ? _savedJobs.count : null;
      final label = count == null
          ? 'Việc làm đã lưu'
          : 'Việc làm đã lưu ($count)';
      if (compact) {
        return IconButton(
          tooltip: label,
          onPressed: _openSavedJobs,
          icon: Badge(
            isLabelVisible: (count ?? 0) > 0,
            label: Text('${count ?? 0}'),
            child: const Icon(
              Icons.bookmark_border_rounded,
              color: AppColors.blue,
            ),
          ),
        );
      }
      return OutlinedButton.icon(
        onPressed: _openSavedJobs,
        icon: const Icon(Icons.bookmark_border_rounded),
        label: Text(label),
      );
    },
  );
  Widget _jobSection(bool wide) {
    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final compact =
                constraints.maxWidth < 560 ||
                MediaQuery.textScalerOf(context).scale(14) > 18;
            return Row(
              children: [
                Expanded(
                  child: Text(
                    'Việc làm đang tuyển',
                    style: TextStyle(
                      fontSize: compact ? 18 : 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _savedShortcut(compact: compact),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Làm mới danh sách',
                  onPressed: () => _loadJobs(),
                  icon: const Icon(
                    Icons.refresh_rounded,
                    color: AppColors.blue,
                  ),
                ),
              ],
            );
          },
        ),

        const SizedBox(height: 7),

        Text(
          _loading
              ? 'Đang tìm kiếm công việc...'
              : 'Tìm thấy $_totalJobs công việc '
                    'phù hợp với bộ lọc.',
          style: const TextStyle(color: AppColors.muted, fontSize: 13),
        ),

        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            if (_salaryRange != null)
              InputChip(
                label: Text(_salaryRangeLabel),
                onDeleted: () {
                  setState(() {
                    _salaryRange = null;
                    _includeNegotiable = false;
                  });
                  _loadJobs();
                },
              ),
            if (_salaryType != 'all')
              InputChip(
                label: Text(
                  _salaryType == 'disclosed'
                      ? 'Có công bố lương'
                      : 'Lương thỏa thuận',
                ),
                onDeleted: () {
                  setState(() => _salaryType = 'all');
                  _loadJobs();
                },
              ),
            if (_sort != 'newest')
              InputChip(
                label: Text(
                  _sortOptions.firstWhere((item) => item.value == _sort).label,
                ),
                onDeleted: () {
                  setState(() => _sort = 'newest');
                  _loadJobs();
                },
              ),
          ],
        ),
        const SizedBox(height: 18),

        _jobResults(),
      ],
    );

    // Dành toàn bộ chiều rộng cho lưới; giữ mẹo và bộ lọc bên dưới.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        main,
        const SizedBox(height: 25),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _careerTips()),
              const SizedBox(width: 16),
              Expanded(child: _filterSummary()),
            ],
          )
        else ...[
          _careerTips(),
          const SizedBox(height: 12),
          _filterSummary(),
        ],
      ],
    );
  }

  Widget _jobResults() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 65),
        child: Center(
          child: Column(
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 18),
              Text(
                'Salio đang tải việc làm...',
                style: TextStyle(color: AppColors.muted),
              ),
            ],
          ),
        ),
      );
    }

    if (_error != null && _jobs.isEmpty) {
      return _messageState(
        icon: Icons.wifi_off_rounded,
        title: 'Không thể tải việc làm',
        description: _error!,
        buttonText: 'Thử lại',
        onPressed: () => _loadJobs(page: _failedPage ?? 1),
      );
    }

    if (_jobs.isEmpty) {
      return _messageState(
        icon: Icons.search_off_rounded,
        title: 'Chưa tìm thấy công việc',
        description:
            'Bạn hãy thử từ khóa khác '
            'hoặc bỏ bớt các điều kiện lọc.',
        buttonText: 'Xóa bộ lọc',
        onPressed: _clearSearch,
      );
    }

    return Column(
      children: [
        JobGrid(
          jobs: _jobs,
          savedJobs: _savedJobs,
          onOpen: (job) => setState(() => _selectedJobId = job.id),
        ),
        const SizedBox(height: 12),

        if (_error != null) ...[
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFFB85462)),
          ),
          const SizedBox(height: 10),
        ],

        if (_totalPages > 1) _pagination(),
        const SizedBox(height: 11),
        Text(
          'Đang hiển thị ${(_page - 1) * _pageSize + 1}–'
          '${(_page - 1) * _pageSize + _jobs.length}/$_totalJobs công việc',
          style: const TextStyle(color: AppColors.muted, fontSize: 11),
        ),
      ],
    );
  }

  Widget _pagination() {
    // Tối đa 5 số trang để vừa cả màn hình nhỏ.
    final maxStart = _totalPages > 5 ? _totalPages - 4 : 1;
    final start = (_page - 2).clamp(1, maxStart).toInt();
    final end = (start + 4).clamp(1, _totalPages).toInt();
    Widget pageButton(int page) {
      final selected = page == _page;
      return SizedBox(
        width: 40,
        height: 40,
        child: Semantics(
          selected: selected,
          child: OutlinedButton(
            onPressed: selected ? null : () => _goToPage(page),
            style: OutlinedButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(40, 40),
              backgroundColor: Colors.white,
              foregroundColor: AppColors.blue,
              disabledBackgroundColor: AppColors.blue,
              disabledForegroundColor: Colors.white,
              side: BorderSide(
                color: selected ? AppColors.blue : AppColors.border,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              '$page',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 5,
            runSpacing: 6,
            children: [
              IconButton(
                tooltip: 'Trang trước',
                onPressed: _page > 1 ? () => _goToPage(_page - 1) : null,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              for (int i = start; i <= end; i++) pageButton(i),
              IconButton(
                tooltip: 'Trang sau',
                onPressed: _page < _totalPages
                    ? () => _goToPage(_page + 1)
                    : null,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            'Trang $_page/$_totalPages',
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _messageState({
    required IconData icon,
    required String title,
    required String description,
    required String buttonText,
    required VoidCallback onPressed,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 45),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppColors.blue, size: 50),
          const SizedBox(height: 15),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.navy,
              fontWeight: FontWeight.w800,
              fontSize: 17,
            ),
          ),
          const SizedBox(height: 9),
          Text(
            description,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted, height: 1.6),
          ),
          const SizedBox(height: 17),
          OutlinedButton(onPressed: onPressed, child: Text(buttonText)),
        ],
      ),
    );
  }

  // ======================================
  // KHỐI THÔNG TIN BỔ TRỢ
  // ======================================

  Widget _careerTips() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFEBF4FF), Color(0xFFF2F9FF)],
        ),
        borderRadius: BorderRadius.circular(23),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.auto_awesome_rounded, color: AppColors.blue, size: 29),
          SizedBox(height: 15),
          Text(
            'Góc nghề nghiệp',
            style: TextStyle(
              fontSize: 18,
              color: AppColors.navy,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 10),
          Text(
            '3 bước chuẩn bị hồ sơ ứng tuyển',
            style: TextStyle(
              fontSize: 13,
              color: AppColors.blueDark,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 16),
          _TipRow(number: '01', text: 'Cập nhật thông tin và kỹ năng.'),
          SizedBox(height: 11),
          _TipRow(number: '02', text: 'Điều chỉnh CV cho từng vị trí.'),
          SizedBox(height: 11),
          _TipRow(number: '03', text: 'Đọc kỹ yêu cầu trước khi nộp.'),
          SizedBox(height: 15),
          Text(
            'Salio đồng hành cùng hành trình '
            'phát triển nghề nghiệp của bạn.',
            style: TextStyle(color: AppColors.muted, fontSize: 12, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _filterSummary() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Tùy chỉnh tìm kiếm',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Bạn có thể kết hợp từ khóa, '
            'địa điểm và hình thức làm việc '
            'để tìm kết quả phù hợp hơn.',
            style: TextStyle(color: AppColors.muted, fontSize: 12, height: 1.6),
          ),
          const SizedBox(height: 15),
          OutlinedButton.icon(
            onPressed: _openFilters,
            icon: const Icon(Icons.tune_rounded, size: 17),
            label: const Text('Mở bộ lọc'),
          ),
        ],
      ),
    );
  }

  // ======================================
  // TRANG CÁ NHÂN
  // ======================================

  Widget _profilePage() {
    return CandidateProfileScreen(
      session: widget.session,
      onLogout: widget.onLogout,
      startWithCvs: _openCvDirectly,
    );
  }
}

// ======================================
// MODEL PHỤ CỦA GIAO DIỆN
// ======================================

class _FilterOption {
  final String? value;
  final String label;

  const _FilterOption(this.value, this.label);
}

class _FilterResult {
  final String? workplace;
  final String? employment;

  final String? salaryRange;
  final String salaryType;
  final String sort;
  final bool includeNegotiable;

  const _FilterResult(
    this.workplace,
    this.employment,
    this.salaryRange,
    this.salaryType,
    this.sort,
    this.includeNegotiable,
  );
}

class _FeatureInfo {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color background;
  final Color foreground;
  final int tab;

  const _FeatureInfo(
    this.title,
    this.subtitle,
    this.icon,
    this.background,
    this.foreground,
    this.tab,
  );
}

class _TipRow extends StatelessWidget {
  final String number;
  final String text;

  const _TipRow({required this.number, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            number,
            style: const TextStyle(
              color: AppColors.blue,
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              text,
              style: const TextStyle(
                color: AppColors.navy,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
