import 'dart:convert';
import 'package:flutter/material.dart';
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
  const CompanyDirectoryScreen({super.key, required this.onOpenJob, this.candidateToken, this.savedJobs});
  @override
  State<CompanyDirectoryScreen> createState() => _CompanyDirectoryScreenState();
}

class _CompanyDirectoryScreenState extends State<CompanyDirectoryScreen> {
  final _search = TextEditingController();
  late Future<Map<String, dynamic>> _future;
  String _keyword = '';
  int _page = 1;
  @override
  void initState() { super.initState(); _future = _load(); }
  @override
  void dispose() { _search.dispose(); super.dispose(); }
  Future<Map<String, dynamic>> _load() async {
    final uri = ApiConfig.uri('/api/company-media/public/companies').replace(queryParameters: {'page': '$_page', 'limit': '12', if (_keyword.isNotEmpty) 'keyword': _keyword});
    final response = await http.get(uri, headers: {'Accept': 'application/json'}).timeout(const Duration(seconds: 20));
    final json = jsonDecode(utf8.decode(response.bodyBytes));
    if (json is! Map || response.statusCode != 200 || json['success'] == false || json['data'] is! Map) {
      throw Exception(json is Map ? json['message'] ?? 'Không tải được công ty.' : 'Phản hồi không hợp lệ.');
    }
    return Map<String, dynamic>.from(json['data'] as Map);
  }
  void _find({int page = 1, bool useInput = true}) {
    setState(() { if (useInput) _keyword = _search.text.trim(); _page = page; _future = _load(); });
  }
  void _open(String id) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CandidateCompanyDetailScreen.byId(companyId: id, onOpenJob: widget.onOpenJob, candidateToken: widget.candidateToken, savedJobs: widget.savedJobs)));
  }
  Widget _banner() => Container(
    width: double.infinity,
    constraints: const BoxConstraints(minHeight: 170),
    decoration: BoxDecoration(color: const Color(0xFF285FC0), borderRadius: BorderRadius.circular(22), image: DecorationImage(image: const AssetImage(SalioAssets.companies), fit: BoxFit.cover, colorFilter: ColorFilter.mode(const Color(0xFF173758).withValues(alpha: .68), BlendMode.srcOver), onError: (_, __) {})),
    padding: const EdgeInsets.all(24),
    child: const Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
      Text('SALIO · DANH BẠ DOANH NGHIỆP', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w800)), SizedBox(height: 10),
      Text('Khám phá công ty', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)), SizedBox(height: 8),
      Text('Tìm hiểu doanh nghiệp và những cơ hội nghề nghiệp đang mở.', style: TextStyle(color: Colors.white, fontSize: 13)),
    ]),
  );
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _banner(), const SizedBox(height: 16),
    Row(children: [Expanded(child: TextField(controller: _search, maxLength: 150, textInputAction: TextInputAction.search, onSubmitted: (_) => _find(), decoration: const InputDecoration(hintText: 'Tìm tên công ty...', prefixIcon: Icon(Icons.search), counterText: ''))), const SizedBox(width: 8), FilledButton(onPressed: () => _find(), child: const Text('Tìm'))]),
    Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: () { _search.clear(); _find(); }, icon: const Icon(Icons.refresh), label: const Text('Tất cả công ty'))),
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
