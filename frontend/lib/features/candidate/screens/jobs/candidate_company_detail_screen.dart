import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../../../core/config/api_config.dart';

/// Trang hồ sơ công ty dùng chung
/// cho Candidate và Recruiter.
class CandidateCompanyDetailScreen extends StatefulWidget {
  final String jobId;

  final String? ownerToken;
  final VoidCallback? onEdit;

  // Constructor cũ dành cho Candidate.
  // Không ảnh hưởng job_detail_screen.dart.
  const CandidateCompanyDetailScreen({
    super.key,
    required this.jobId,
  })  : ownerToken = null,
        onEdit = null;

  // Constructor bổ sung dành cho Recruiter.
  const CandidateCompanyDetailScreen.owner({
    super.key,
    required String accessToken,
    required this.onEdit,
  })  : jobId = '',
        ownerToken = accessToken;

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

  bool get _isOwner => widget.ownerToken != null;

  int _imageVersion = 0;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  // ==================================================
  // LẤY DỮ LIỆU CÔNG TY
  // ==================================================

  Future<Map<String, dynamic>> _load() async {
    _imageVersion = DateTime.now().millisecondsSinceEpoch;

    final path = _isOwner
        ? '/api/company-media/me/profile'
        : '/api/company-media/public/from-job/'
            '${Uri.encodeComponent(widget.jobId)}';

    final response = await http.get(
      ApiConfig.uri(path),
      headers: {
        'Accept': 'application/json',
        if (_isOwner)
          'Authorization': 'Bearer ${widget.ownerToken}',
      },
    ).timeout(const Duration(seconds: 25));

    final decoded = jsonDecode(
      utf8.decode(response.bodyBytes),
    );

    if (decoded is! Map) {
      throw Exception('Dữ liệu công ty không hợp lệ.');
    }

    if (response.statusCode != 200 ||
        decoded['success'] == false) {
      throw Exception(
        decoded['message'] ??
            'Không tải được hồ sơ công ty.',
      );
    }

    return Map<String, dynamic>.from(
      decoded['data'] as Map,
    );
  }

  void _reload() {
    setState(() {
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
              child: Icon(
                fallback,
                color: const Color(0xFF6794CA),
                size: 46,
              ),
            );
          },
        ),
      ),
    );
  }

  // ==================================================
  // KHỐI NỘI DUNG
  // ==================================================

  Widget _textCard(
    String title,
    IconData icon,
    String content,
  ) {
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
            content.trim().isEmpty
                ? 'Chưa cập nhật'
                : content,
            style: const TextStyle(
              color: _navy,
              height: 1.65,
              fontSize: 14,
            ),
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
            Icon(
              Icons.lock_outline,
              color: Color(0xFF9C612D),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Công ty đang bị tạm khóa bởi quản trị viên. '
                'Vui lòng liên hệ Admin.',
                style: TextStyle(
                  color: Color(0xFF9C612D),
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      height: 48,
      child: FilledButton.icon(
        onPressed: widget.onEdit,
        icon: const Icon(Icons.edit_outlined),
        label: const Text('Chỉnh sửa hồ sơ công ty'),
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF548BD0),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  // ==================================================
  // THÔNG TIN CÔNG TY
  // ==================================================

  Widget _content(Map<String, dynamic> data) {
    final company = Map<String, dynamic>.from(
      data['company'] as Map,
    );

    final jobs =
        data['jobs'] is List ? data['jobs'] as List : const [];

    final id = company['id']?.toString() ?? '';

    final name =
        company['name']?.toString() ?? 'Doanh nghiệp';

    final coverUrl = ApiConfig.uri(
      '/api/company-media/$id/cover',
    ).replace(
      queryParameters: {
        'v': '$_imageVersion',
      },
    ).toString();

    final logoUrl = company['hasLogo'] == true
        ? ApiConfig.uri(
            '/api/company-media/$id/logo',
          ).replace(
            queryParameters: {
              'v': '$_imageVersion',
            },
          ).toString()
        : company['logoUrl']?.toString() ?? '';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 1050,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 5),

              // ========================================
              // ẢNH BÌA
              // ========================================

              if (company['hasCover'] == true)
                _photo(
                  coverUrl,
                  height: 230,
                  fallback: Icons.landscape_outlined,
                )
              else
                Container(
                  height: 185,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFF275AA7),
                        Color(0xFF85B7EE),
                      ],
                    ),
                  ),
                  child: const Icon(
                    Icons.apartment_rounded,
                    size: 65,
                    color: Colors.white,
                  ),
                ),

              const SizedBox(height: 20),

              // ========================================
              // LOGO VÀ TÊN CÔNG TY
              // ========================================

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: _border),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: logoUrl.isNotEmpty
                        ? Image.network(
                            logoUrl,
                            fit: BoxFit.contain,
                            errorBuilder: (
                              context,
                              error,
                              stackTrace,
                            ) {
                              return const Icon(
                                Icons.apartment_rounded,
                                size: 40,
                                color: _blue,
                              );
                            },
                          )
                        : const Icon(
                            Icons.apartment_rounded,
                            color: Color(0xFF4A8AD0),
                            size: 40,
                          ),
                  ),

                  const SizedBox(width: 17),

                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: _navy,
                          ),
                        ),

                        const SizedBox(height: 5),

                        Text(
                          company['industry']?.toString() ?? '',
                          style: const TextStyle(
                            fontSize: 14,
                            color: _muted,
                          ),
                        ),

                        const SizedBox(height: 5),

                        Text(
                          jobs.length == 20
                              ? 'Hiển thị 20 vị trí đang tuyển'
                              : '${jobs.length} vị trí đang tuyển',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF407DBE),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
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

              // ========================================
              // THÔNG TIN LIÊN HỆ
              // ========================================

              _textCard(
                'Thông tin liên hệ',
                Icons.location_on_outlined,
                'Địa chỉ: ${_displayText(company['address'])}\n'
                'Website: ${_displayText(company['website'])}',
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
                  style: TextStyle(
                    color: _muted,
                  ),
                ),

              for (final raw in jobs)
                if (raw is Map) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(17),
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      color: Colors.white,
                      border: Border.all(color: _border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEAF2FF),
                            borderRadius:
                                BorderRadius.circular(13),
                          ),
                          child: const Icon(
                            Icons.work_outline_rounded,
                            color: _blue,
                          ),
                        ),

                        const SizedBox(width: 12),

                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Text(
                                raw['title']?.toString() ??
                                    'Tin tuyển dụng',
                                style: const TextStyle(
                                  color: _navy,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),

                              const SizedBox(height: 5),

                              Text(
                                raw['location']?.toString() ?? '',
                                style: const TextStyle(
                                  color: _muted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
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

      appBar: AppBar(
        title: Text(
          _isOwner ? 'Công ty của tôi' : 'Hồ sơ công ty',
        ),
        backgroundColor: Colors.white,
        automaticallyImplyLeading: !_isOwner,
        actions: [
          IconButton(
            tooltip: 'Tải lại hồ sơ',
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),

      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(
              child: CircularProgressIndicator(),
            );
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
                      style: const TextStyle(
                        color: _muted,
                      ),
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
    );
  }
}