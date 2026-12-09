import 'dart:convert';
import 'package:flutter/material.dart';
import '../../../../core/widgets/salio_banner.dart';
import 'package:http/http.dart' as http;
import '../../../../core/config/api_config.dart';
import '../../../../core/config/salio_assets.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/company_logo.dart';
import 'candidate_company_detail_screen.dart';
import '../../data/saved_jobs_controller.dart';

/// Danh bạ doanh nghiệp dùng chung, chỉ đọc dữ liệu công khai.
class CompanyDirectoryScreen extends StatefulWidget {
  final ValueChanged<String> onOpenJob;
  final String? candidateToken;
  final SavedJobsController? savedJobs;
  final bool fullWidth;
  final bool showBanner;

  const CompanyDirectoryScreen({
    super.key,
    required this.onOpenJob,
    this.candidateToken,
    this.savedJobs,
    this.fullWidth = false,
    this.showBanner = true,
  });
  @override
  State<CompanyDirectoryScreen> createState() => _CompanyDirectoryScreenState();
}

class _CompanyDirectoryScreenState extends State<CompanyDirectoryScreen> {
  final _search = TextEditingController();
  final _locationInput = TextEditingController();
  late Future<Map<String, dynamic>> _future;
  String _keyword = '';
  String _location = '';
  int _page = 1;
  @override
  void initState() { super.initState(); _future = _load(); }
  @override
  void dispose() { _search.dispose(); _locationInput.dispose(); super.dispose(); }
  Future<Map<String, dynamic>> _load() async {
    final uri = ApiConfig.uri('/api/company-media/public/companies').replace(queryParameters: {'page': '$_page', 'limit': '12', if (_keyword.isNotEmpty) 'keyword': _keyword, if (_location.isNotEmpty) 'location': _location});
    final response = await http.get(uri, headers: {'Accept': 'application/json'}).timeout(const Duration(seconds: 20));
    final json = jsonDecode(utf8.decode(response.bodyBytes));
    if (json is! Map || response.statusCode != 200 || json['success'] == false || json['data'] is! Map) {
      throw Exception(json is Map ? json['message'] ?? 'Không tải được công ty.' : 'Phản hồi không hợp lệ.');
    }
    return Map<String, dynamic>.from(json['data'] as Map);
  }
  void _find({int page = 1, bool useInput = true}) {
    setState(() { if (useInput) { _keyword = _search.text.trim(); _location = _locationInput.text.trim(); } _page = page; _future = _load(); });
  }
  void _open(String id) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CandidateCompanyDetailScreen.byId(companyId: id, onOpenJob: widget.onOpenJob, candidateToken: widget.candidateToken, savedJobs: widget.savedJobs)));
  }
  Widget _banner() => SalioBanner(
    fullWidth: widget.fullWidth, imagePath: SalioAssets.companies,
    eyebrow: 'SALIO  /  DANH BẠ DOANH NGHIỆP', title: 'Khám phá công ty',
    subtitle: 'Tìm hiểu doanh nghiệp và những cơ hội nghề nghiệp đang mở.',
    mobileMinHeight: 185, mobilePadding: 23,
  );

  Widget _filters() => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppColors.border)),
    child: LayoutBuilder(builder: (context, box) {
      final name = TextField(controller: _search, maxLength: 150, textInputAction: TextInputAction.search,
        onSubmitted: (_) => _find(), decoration: const InputDecoration(labelText: 'Tên công ty', hintText: 'Ví dụ: ABC Technology', prefixIcon: Icon(Icons.search), counterText: ''));
      final location = TextField(controller: _locationInput, maxLength: 150, textInputAction: TextInputAction.search,
        onSubmitted: (_) => _find(), decoration: const InputDecoration(labelText: 'Địa điểm công ty', hintText: 'Ví dụ: Đà Nẵng', prefixIcon: Icon(Icons.location_on_outlined), counterText: ''));
      final submit = FilledButton.icon(onPressed: () => _find(), icon: const Icon(Icons.search), label: const Text('Tìm công ty'));
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Tìm doanh nghiệp phù hợp', style: TextStyle(fontSize: 17, color: AppColors.navy, fontWeight: FontWeight.w800)),
        const SizedBox(height: 14),
        if (box.maxWidth >= 650) Row(children: [Expanded(flex: 3, child: name), const SizedBox(width: 12), Expanded(flex: 2, child: location), const SizedBox(width: 12), submit])
        else Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [name, const SizedBox(height: 10), location, const SizedBox(height: 10), submit]),
        Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: () { _search.clear(); _locationInput.clear(); _find(); }, icon: const Icon(Icons.refresh), label: const Text('Tất cả công ty'))),
      ]);
    }),
  );
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    if (widget.showBanner) ...[
      _banner(),
      const SizedBox(height: 18),
    ],
    Padding(padding: widget.fullWidth ? const EdgeInsets.symmetric(horizontal: 24) : EdgeInsets.zero,
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: widget.fullWidth ? 1160 : double.infinity,
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _filters(), const SizedBox(height: 20),
    FutureBuilder<Map<String, dynamic>>(future: _future, builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
      if (snap.hasError) return Column(children: [Text(snap.error.toString()), OutlinedButton(onPressed: () => _find(page: _page, useInput: false), child: const Text('Thử lại'))]);
      final data = snap.data!;
      final companies = (data['companies'] as List? ?? []).whereType<Map>().toList();
      final pagination = data['pagination'] as Map? ?? {};
      final total = int.tryParse('${pagination['total']}') ?? companies.length;
      final pages = int.tryParse('${pagination['totalPages']}') ?? 1;
      if (companies.isEmpty) return const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('Không tìm thấy công ty phù hợp.')));
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('$total công ty', style: const TextStyle(color: AppColors.muted)), const SizedBox(height: 12),
        LayoutBuilder(builder: (context, box) {
          final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
          final cols = scale > 1.5 ? 1 : box.maxWidth >= 780 ? 3 : box.maxWidth >= 320 ? 2 : 1;
          final width = ((box.maxWidth - (cols - 1) * 12) / cols).floorToDouble();
          return Wrap(
            spacing: 12, runSpacing: 12,
            children: [for (final company in companies)
              SizedBox(width: width, child: _CompanyCard(
                key: ValueKey(company['id']), company: company,
                onTap: () => _open(company['id'].toString()),
              )),
            ],
          );
        }), const SizedBox(height: 12),
        if (pages > 1) Row(mainAxisAlignment: MainAxisAlignment.center, children: [IconButton(tooltip: 'Trang trước', onPressed: _page > 1 ? () => _find(page: _page - 1, useInput: false) : null, icon: const Icon(Icons.chevron_left)), Text('Trang $_page/$pages'), IconButton(tooltip: 'Trang sau', onPressed: _page < pages ? () => _find(page: _page + 1, useInput: false) : null, icon: const Icon(Icons.chevron_right))]),
      ]);
    }),
    const SizedBox(height: 24),
          ]),
        ),
      ),
    ),
  ]);
}

class _CompanyCard extends StatefulWidget {
  final Map company;
  final VoidCallback onTap;
  const _CompanyCard({super.key, required this.company, required this.onTap});

  @override
  State<_CompanyCard> createState() => _CompanyCardState();
}

class _CompanyCardState extends State<_CompanyCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
    final c = widget.company;
    final id = Uri.encodeComponent(c['id'].toString());
    final logo = c['hasLogo'] == true
        ? ApiConfig.uri('/api/company-media/$id/logo').toString()
        : c['logoUrl']?.toString() ?? '';
    final compact = box.maxWidth < 250;
    final coverHeight = compact ? 76.0 : 102.0;
    final logoSize = compact ? 48.0 : 58.0;
    final outer = logoSize + 8;
    final name = c['name']?.toString() ?? 'Công ty';
    final industry = c['industry']?.toString() ?? 'Chưa cập nhật';
    final titleSize = compact ? 13.0 : 15.0;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _hover ? AppColors.blue : AppColors.border),
          boxShadow: [BoxShadow(color: AppColors.navy.withValues(alpha: _hover ? .12 : .035), blurRadius: _hover ? 16 : 7, offset: const Offset(0, 4))]),
        child: Material(color: Colors.transparent, clipBehavior: Clip.antiAlias, borderRadius: BorderRadius.circular(18),
          child: InkWell(onTap: widget.onTap, child: Column(children: [
            Stack(alignment: Alignment.topCenter, children: [
              SizedBox(height: coverHeight + outer / 2, width: double.infinity),
              Positioned(top: 0, left: 0, right: 0, child: SizedBox(height: coverHeight,
                child: c['hasCover'] == true
                    ? Image.network(ApiConfig.uri('/api/company-media/$id/cover').toString(), fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _coverFallback())
                    : _coverFallback(),
              )),
              Positioned(top: coverHeight - outer / 2, child: Container(
                width: outer, height: outer, padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white,
                  boxShadow: [BoxShadow(color: AppColors.navy.withValues(alpha: .12), blurRadius: 8, offset: const Offset(0, 3))]),
                child: CompanyLogo(url: logo, size: logoSize, radius: logoSize / 2),
              )),
            ]),
            Padding(padding: EdgeInsets.fromLTRB(compact ? 10 : 15, 10, compact ? 10 : 15, 14), child: Column(children: [
              SizedBox(height: MediaQuery.textScalerOf(context).scale(titleSize) * 2 * 1.35,
                child: Center(child: Tooltip(message: name, child: Text(name, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.navy, fontSize: titleSize, fontWeight: FontWeight.w800, height: 1.35))))),
              const SizedBox(height: 5),
              Tooltip(message: industry, child: Text(industry, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.muted, fontSize: 12, height: 1.35))),
               const SizedBox(height: 7),
               Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                 const Icon(Icons.location_on_outlined, size: 14, color: AppColors.muted),
                 const SizedBox(width: 4),
                 Flexible(child: Text(c['address']?.toString().trim().isNotEmpty == true ? c['address'].toString() : 'Chưa cập nhật địa chỉ',
                   maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 11))),
               ]),
               const SizedBox(height: 12),
               Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
                decoration: BoxDecoration(color: const Color(0xFFEAF7F2), borderRadius: BorderRadius.circular(10)),
                child: Text('${c['jobCount'] ?? 0} việc đang tuyển', textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.green, fontSize: 12, fontWeight: FontWeight.w700))),
              const SizedBox(height: 12), const Divider(height: 1, color: AppColors.border), const SizedBox(height: 12),
              const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Flexible(child: Text('Xem công ty', style: TextStyle(color: AppColors.blue, fontSize: 12, fontWeight: FontWeight.w700))),
                SizedBox(width: 5), Icon(Icons.arrow_forward_rounded, color: AppColors.blue, size: 15),
              ]),
            ])),
          ])),
        ),
      ),
    );
  });

  Widget _coverFallback() => const DecoratedBox(
    decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFDCE9FF), Color(0xFFADC8F0)])),
    child: Center(child: Icon(Icons.apartment_rounded, color: AppColors.blue, size: 30)),
  );
}
