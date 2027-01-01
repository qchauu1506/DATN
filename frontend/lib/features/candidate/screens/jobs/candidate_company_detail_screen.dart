import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../../../core/widgets/salio_banner.dart';
import '../../../../core/config/api_config.dart';
import '../../../../core/widgets/company_logo.dart';
import '../../data/job_api.dart';
import '../../data/job_model.dart';
import '../../data/saved_jobs_controller.dart';
import '../../widgets/job_grid.dart';
import '../../../shared/reviews/company_reviews_panel.dart';
import '../../../shared/reports/report_violation_button.dart';

/// Trang hồ sơ công ty dùng chung
/// cho Candidate và Recruiter.
class CandidateCompanyDetailScreen extends StatefulWidget {
  final String jobId;
  final String? companyId;
  final ValueChanged<String>? onOpenJob;

  final String? candidateToken;
  final SavedJobsController? savedJobs;
  final String? ownerToken;
  final VoidCallback? onEdit;

  // Constructor cũ dành cho Candidate.
  // Không ảnh hưởng job_detail_screen.dart.
  const CandidateCompanyDetailScreen({
    super.key,
    required this.jobId,
    this.onOpenJob,
    this.candidateToken,
    this.savedJobs,
  }) : companyId = null,
       ownerToken = null,
       onEdit = null;

  // Mở trực tiếp từ danh bạ công ty, không cần có tin tuyển dụng.
  const CandidateCompanyDetailScreen.byId({
    super.key,
    required this.companyId,
    this.onOpenJob,
    this.candidateToken,
    this.savedJobs,
  }) : jobId = '',
       ownerToken = null,
       onEdit = null;

  // Constructor bổ sung dành cho Recruiter.
  const CandidateCompanyDetailScreen.owner({
    super.key,
    required String accessToken,
    required this.onEdit,
    this.onOpenJob,
  }) : companyId = null,
       jobId = '',
       ownerToken = accessToken,
       candidateToken = null,
       savedJobs = null;

  @override
  State<CandidateCompanyDetailScreen> createState() =>
      _CandidateCompanyDetailScreenState();
}

class _CandidateCompanyDetailScreenState
    extends State<CandidateCompanyDetailScreen> {
  static const _navy = Color(0xFF203653);
  static const _muted = Color(0xFF6C7E97);
  static const _border = Color(0xFFE4EAF2);
  static const _blue = Color(0xFF4786CC);

  late Future<Map<String, dynamic>> _future;
  SavedJobsController? _ownSavedJobs;
  SavedJobsController? get _savedJobs => widget.savedJobs ?? _ownSavedJobs;

  bool get _isOwner => widget.ownerToken != null;

  int _imageVersion = 0;
  String? _publicCompanyId;
  int _jobsPage = 1;

  @override
  void initState() {
    super.initState();
    if (widget.savedJobs == null && widget.candidateToken?.isNotEmpty == true) {
      _ownSavedJobs = SavedJobsController(widget.candidateToken!)..refresh();
    }
    _future = _load();
  }

  @override
  void dispose() {
    _ownSavedJobs?.dispose();
    super.dispose();
  }

  // ==================================================
  // LẤY DỮ LIỆU CÔNG TY
  // ==================================================

  Future<Map<String, dynamic>> _load() async {
    _imageVersion = DateTime.now().millisecondsSinceEpoch;

    final id = widget.companyId ?? _publicCompanyId;
    final path = _isOwner
        ? '/api/company-media/me/profile'
        : id != null
        ? '/api/company-media/public/company/${Uri.encodeComponent(id)}'
        : '/api/company-media/public/from-job/${Uri.encodeComponent(widget.jobId)}';
    final data = await _request(
      path,
      page: !_isOwner && id != null ? _jobsPage : null,
    );
    // Từ tin tuyển dụng: giữ kiểm tra công khai của route cũ,
    // sau đó chuyển sang API theo công ty để có phân trang đầy đủ.
    if (!_isOwner && id == null) {
      final company = data['company'];
      if (company is Map && company['id'] is String) {
        _publicCompanyId = company['id'] as String;
        return _request(
          '/api/company-media/public/company/${Uri.encodeComponent(_publicCompanyId!)}',
          page: _jobsPage,
        );
      }
    }
    return data;
  }

  Future<Map<String, dynamic>> _request(String path, {int? page}) async {
    final base = ApiConfig.uri(path);
    final uri = page == null
        ? base
        : base.replace(queryParameters: {'page': '$page', 'limit': '20'});
    final response = await http
        .get(
          uri,
          headers: {
            'Accept': 'application/json',
            if (_isOwner) 'Authorization': 'Bearer ${widget.ownerToken}',
          },
        )
        .timeout(const Duration(seconds: 25));

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));

    if (decoded is! Map) {
      throw Exception('Dữ liệu công ty không hợp lệ.');
    }

    if (response.statusCode != 200 || decoded['success'] == false) {
      throw Exception(decoded['message'] ?? 'Không tải được hồ sơ công ty.');
    }

    return Map<String, dynamic>.from(decoded['data'] as Map);
  }

  void _reload() {
    setState(() {
      _jobsPage = 1;
      _future = _load();
    });
  }

  String _displayText(dynamic value) {
    final text = value?.toString().trim() ?? '';

    return text.isEmpty ? 'Chưa cập nhật' : text;
  }

  // ==================================================
  // HIỂN THỊ HÌNH ẢNH
  // ==================================================

  Widget _photo(
    String url, {
    required double height,
    required IconData fallback,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: double.infinity,
        height: height,
        color: const Color(0xFFE8F1FF),
        child: Image.network(
          url,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return Center(
              child: Icon(fallback, color: const Color(0xFF6794CA), size: 46),
            );
          },
        ),
      ),
    );
  }

  // ==================================================
  // KHỐI NỘI DUNG
  // ==================================================

  Widget _textCard(String title, IconData icon, String content) {
    return Container(
      padding: const EdgeInsets.all(21),
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: _blue),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: _navy,
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          SelectableText(
            content.trim().isEmpty ? 'Chưa cập nhật' : content,
            style: const TextStyle(color: _navy, height: 1.65, fontSize: 14),
          ),
        ],
      ),
    );
  }

  // ==================================================
  // NÚT CHỈNH SỬA DÀNH CHO RECRUITER
  // ==================================================

  Widget _ownerActions(Map<String, dynamic> company) {
    if (!_isOwner) {
      return const SizedBox.shrink();
    }

    if (company['status'] == 'suspended') {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF2E8),
          borderRadius: BorderRadius.circular(15),
        ),
        child: const Row(
          children: [
            Icon(Icons.lock_outline, color: Color(0xFF9C612D)),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Công ty đang bị tạm khóa bởi quản trị viên. '
                'Vui lòng liên hệ Admin.',
                style: TextStyle(color: Color(0xFF9C612D), height: 1.5),
              ),
            ),
          ],
        ),
      );
    }

    return Align(
      alignment: Alignment.centerRight,
      child: FilledButton.icon(
        onPressed: widget.onEdit,
        icon: const Icon(Icons.edit_outlined),
        label: const Text('Chỉnh sửa hồ sơ công ty'),
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF548BD0),
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  // Logo nằm chính giữa, chồng lên mép dưới ảnh bìa.
  Widget _companyHeader({
    required Map<String, dynamic> company,
    required String name,
    required String logoUrl,
    required String coverUrl,
    required String jobCount,
  }) {
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 650;
        final coverHeight = wide ? 260.0 : 175.0;
        final avatarSize = wide ? 112.0 : 90.0;
        final outerSize = avatarSize + 10;
        return Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: _border),
            borderRadius: BorderRadius.circular(23),
          ),
          child: Column(
            children: [
              Stack(
                alignment: Alignment.topCenter,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: coverHeight + outerSize / 2,
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: company['hasCover'] == true
                        ? _photo(
                            coverUrl,
                            height: coverHeight,
                            fallback: Icons.landscape_outlined,
                          )
                        : Container(
                            height: coverHeight,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              gradient: const LinearGradient(
                                colors: [Color(0xFF275AA7), Color(0xFF85B7EE)],
                              ),
                            ),
                            child: const Icon(
                              Icons.apartment_rounded,
                              size: 65,
                              color: Colors.white,
                            ),
                          ),
                  ),
                  Positioned(
                    top: coverHeight - outerSize / 2,
                    child: Container(
                      width: outerSize,
                      height: outerSize,
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: _navy.withValues(alpha: .14),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: CompanyLogo(
                        url: logoUrl,
                        size: avatarSize,
                        radius: avatarSize / 2,
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
                child: Column(
                  children: [
                    Text(
                      name,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _navy,
                        fontSize: wide ? 28 : 23,
                        fontWeight: FontWeight.w800,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      _displayText(company['industry']),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: _muted, fontSize: 14),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF7F2),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.work_outline_rounded,
                            size: 16,
                            color: Color(0xFF249986),
                          ),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              jobCount,
                              style: const TextStyle(
                                color: Color(0xFF249986),
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // Giữ điều hướng hiện có. Nếu màn hình owner chưa truyền callback,
  // mở chi tiết chỉ đọc, không tạo khả năng ứng tuyển cho Recruiter.
  void _openJob(String id) {
    final callback = widget.onOpenJob;
    if (callback != null) {
      callback(id);
      return;
    }
    final future = JobApi().getJobDetail(id);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Chi tiết việc làm'),
        content: SizedBox(
          width: 560,
          child: FutureBuilder<JobModel>(
            future: future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const SizedBox(
                  height: 100,
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError || !snapshot.hasData) {
                return Text(
                  snapshot.error?.toString() ?? 'Không tải được việc làm.',
                );
              }
              final job = snapshot.data!;
              return SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      job.title,
                      style: const TextStyle(
                        color: _navy,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      job.salaryLabel,
                      style: const TextStyle(
                        color: Color(0xFF249986),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(job.location),
                    Text(job.employmentLabel),
                    Text('Hạn: ${job.deadlineLabel}'),
                    const SizedBox(height: 16),
                    _textCard(
                      'Mô tả công việc',
                      Icons.description_outlined,
                      _displayText(job.description),
                    ),
                    const SizedBox(height: 10),
                    _textCard(
                      'Yêu cầu',
                      Icons.checklist_rounded,
                      _displayText(job.requirements),
                    ),
                    const SizedBox(height: 10),
                    _textCard(
                      'Quyền lợi',
                      Icons.card_giftcard_outlined,
                      _displayText(job.benefits),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  // ==================================================
  // THÔNG TIN CÔNG TY
  // ==================================================

  Widget _content(Map<String, dynamic> data) {
    final company = Map<String, dynamic>.from(data['company'] as Map);

    final jobs = data['jobs'] is List ? data['jobs'] as List : const [];

    final id = company['id']?.toString() ?? '';
    final pagination = data['jobsPagination'];
    final totalPages = pagination is Map
        ? int.tryParse('${pagination['totalPages']}') ?? 1
        : 1;
    final total = pagination is Map
        ? int.tryParse('${pagination['total']}') ?? jobs.length
        : jobs.length;

    final name = company['name']?.toString() ?? 'Doanh nghiệp';

    final coverUrl = ApiConfig.uri(
      '/api/company-media/$id/cover',
    ).replace(queryParameters: {'v': '$_imageVersion'}).toString();

    final logoUrl = company['hasLogo'] == true
        ? ApiConfig.uri(
            '/api/company-media/$id/logo',
          ).replace(queryParameters: {'v': '$_imageVersion'}).toString()
        : company['logoUrl']?.toString() ?? '';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1050),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 5),

              _companyHeader(
                company: company,
                name: name,
                logoUrl: logoUrl,
                coverUrl: coverUrl,
                jobCount: _isOwner && jobs.length == 20
                    ? 'Hiển thị 20 vị trí đang tuyển'
                    : '$total vị trí đang tuyển',
              ),

              // ========================================
              // CHỈNH SỬA: CHỈ RECRUITER THẤY
              // ========================================
              if (_isOwner) ...[
                const SizedBox(height: 22),
                _ownerActions(company),
              ],

              const SizedBox(height: 25),

              // ========================================
              // GIỚI THIỆU CÔNG TY
              // ========================================
              _textCard(
                'Về chúng tôi',
                Icons.apartment_outlined,
                company['description']?.toString() ?? '',
              ),

              const SizedBox(height: 15),
              if (!_isOwner &&
                  widget.candidateToken != null &&
                  widget.candidateToken!.isNotEmpty &&
                  id.isNotEmpty) ...[
                ReportViolationButton(
                  accessToken: widget.candidateToken!,
                  role: 'candidate',
                  targetType: 'company',
                  targetId: id,
                  targetTitle: name,
                  label: 'Báo cáo công ty',
                ),
                const SizedBox(height: 15),
              ],

              // ========================================
              // THÔNG TIN LIÊN HỆ
              // ========================================
              _textCard(
                'Thông tin liên hệ',
                Icons.location_on_outlined,
                'Địa chỉ: ${_displayText(company['address'])}\n'
                    'Tỉnh / thành phố: ${_displayText(company['city'])}\n'
                    'Email công ty: ${_displayText(company['email'])}\n'
                    'Số điện thoại: ${_displayText(company['phone'])}\n'
                    'Website: ${_displayText(company['website'])}'
                    "${_isOwner ? '\nMã số thuế: ${_displayText(company['taxCode'])}' : ''}"
                    "${company['companySize'] != null ? '\nQuy mô: ${company['companySize']} nhân viên' : ''}",
              ),

              const SizedBox(height: 26),

              // ========================================
              // DANH SÁCH VIỆC LÀM
              // ========================================
              const Text(
                'Vị trí đang tuyển',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: _navy,
                ),
              ),

              const SizedBox(height: 12),

              if (jobs.isEmpty)
                const Text(
                  'Hiện chưa có tin tuyển dụng còn hiệu lực.',
                  style: TextStyle(color: _muted),
                ),

              if (jobs.isNotEmpty)
                CompanyJobGrid(
                  jobs: jobs.whereType<Map>().toList(),
                  companyName: name,
                  logoUrl: logoUrl,
                  savedJobs: _isOwner ? null : _savedJobs,
                  onOpen: _openJob,
                ),

              if (!_isOwner && totalPages > 1)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: 'Trang trước',
                      onPressed: _jobsPage > 1
                          ? () => setState(() {
                              _jobsPage--;
                              _future = _load();
                            })
                          : null,
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Text('Trang $_jobsPage/$totalPages'),
                    IconButton(
                      tooltip: 'Trang sau',
                      onPressed: _jobsPage < totalPages
                          ? () => setState(() {
                              _jobsPage++;
                              _future = _load();
                            })
                          : null,
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
              // Đánh giá đặt ở cuối trang, sau danh sách và phân trang việc làm.
              if (id.isNotEmpty && company['status'] != 'suspended') ...[
                const SizedBox(height: 28),
                CompanyReviewsPanel(
                  key: ValueKey('reviews-$id'),
                  companyId: id,
                  candidateToken: widget.candidateToken,
                  ownerToken: widget.ownerToken,
                ),
              ],
              const SizedBox(height: 28),
            ],
          ),
        ),
      ),
    );
  }

  // ==================================================
  // GIAO DIỆN CHÍNH
  // ==================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F8FE),
      body: SafeArea(
        child: Column(
          children: [
            if (MediaQuery.sizeOf(context).width >= 768)
              SalioContent(
                maxWidth: 1050,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Row(
                  children: [
                    if (Navigator.of(context).canPop())
                      TextButton.icon(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.arrow_back_rounded),
                        label: const Text('Quay lại'),
                      ),
                    const Spacer(),
                    IconButton(
                      onPressed: _reload,
                      icon: const Icon(Icons.refresh_rounded),
                      tooltip: 'Làm mới dữ liệu',
                    ),
                  ],
                ),
              ),
            Expanded(
              child: FutureBuilder<Map<String, dynamic>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (snapshot.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.cloud_off_outlined,
                              size: 56,
                              color: _muted,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              snapshot.error.toString(),
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: _muted),
                            ),
                            const SizedBox(height: 14),
                            OutlinedButton(
                              onPressed: _reload,
                              child: const Text('Thử lại'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  if (!snapshot.hasData) {
                    return const Center(
                      child: Text('Không có dữ liệu công ty.'),
                    );
                  }

                  return _content(snapshot.data!);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
