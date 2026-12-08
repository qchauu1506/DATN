import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';

class AdminDashboardException implements Exception {
  final String message;

  const AdminDashboardException(this.message);

  @override
  String toString() => message;
}

class AdminDashboardSnapshot {
  final int? totalUsers;
  final int? totalCandidates;
  final int? totalRecruiters;
  final int? totalCompanies;
  final int? totalJobs;
  final int? publishedJobs;
  final int? totalApplications;
  final int? totalReports;
  final int? pendingReports;

  const AdminDashboardSnapshot({
    this.totalUsers,
    this.totalCandidates,
    this.totalRecruiters,
    this.totalCompanies,
    this.totalJobs,
    this.publishedJobs,
    this.totalApplications,
    this.totalReports,
    this.pendingReports,
  });

  bool get hasData => [
        totalUsers,
        totalCandidates,
        totalRecruiters,
        totalCompanies,
        totalJobs,
        publishedJobs,
        totalApplications,
        totalReports,
        pendingReports,
      ].any((value) => value != null);

  static AdminDashboardSnapshot fromResponse(
    Map<String, dynamic> response,
  ) {
    final maps = <Map<String, dynamic>>[];

    void collect(dynamic raw) {
      if (raw is! Map) return;
      final map = Map<String, dynamic>.from(raw);
      maps.add(map);
      for (final key in [
        'data', 'dashboard', 'overview', 'stats', 'statistics',
        'summary', 'metrics', 'totals',
      ]) {
        final nested = map[key];
        if (nested is Map) maps.add(Map<String, dynamic>.from(nested));
      }
    }

    collect(response);
    collect(response['data']);

    int? parseNumber(dynamic value) {
      if (value is int) return value;
      if (value is num) return value.toInt();
      if (value is String) return int.tryParse(value.trim());
      return null;
    }

    dynamic readPath(Map<String, dynamic> source, String path) {
      dynamic value = source;
      for (final part in path.split('.')) {
        if (value is! Map || !value.containsKey(part)) return null;
        value = value[part];
      }
      return value;
    }

    int? pick(List<String> paths) {
      for (final map in maps) {
        for (final path in paths) {
          final value = parseNumber(readPath(map, path));
          if (value != null) return value;
        }
      }
      return null;
    }

    return AdminDashboardSnapshot(
      totalUsers: pick([
        'totalUsers', 'users.total', 'userStats.total', 'total.users',
      ]),
      totalCandidates: pick([
        'totalCandidates', 'users.candidates', 'users.candidate',
        'usersByRole.candidate', 'usersByRole.candidates',
      ]),
      totalRecruiters: pick([
        'totalRecruiters', 'users.recruiters', 'users.recruiter',
        'usersByRole.recruiter', 'usersByRole.recruiters',
      ]),
      totalCompanies: pick([
        'totalCompanies', 'companies.total', 'total.companies',
      ]),
      totalJobs: pick([
        'totalJobs', 'jobs.total', 'total.jobs',
      ]),
      publishedJobs: pick([
        'publishedJobs', 'jobs.published', 'jobs.active',
        'jobsByStatus.published',
      ]),
      totalApplications: pick([
        'totalApplications', 'applications.total', 'total.applications',
      ]),
      totalReports: pick([
        'totalReports', 'reports.total', 'total.reports',
      ]),
      pendingReports: pick([
        'pendingReports', 'reports.pending', 'reports.open',
        'reportsByStatus.pending',
      ]),
    );
  }
}

class AdminDashboardApi {
  final String accessToken;
  final String dashboardPath;

  const AdminDashboardApi({
    required this.accessToken,
    required this.dashboardPath,
  });

  Future<AdminDashboardSnapshot> getOverview() async {
    try {
      final response = await http.get(
        ApiConfig.uri(dashboardPath),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 25));

      Map<String, dynamic> json;
      try {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is! Map) {
          throw const FormatException('JSON object expected');
        }
        json = Map<String, dynamic>.from(decoded);
      } on FormatException {
        throw const AdminDashboardException(
          'Backend không trả về JSON hợp lệ.',
        );
      }

      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          json['success'] == false) {
        throw AdminDashboardException(
          '${json['message'] ?? 'Không tải được thống kê'} '
          '(HTTP ${response.statusCode}).',
        );
      }

      final result = AdminDashboardSnapshot.fromResponse(json);
      if (!result.hasData) {
        throw const AdminDashboardException(
          'Đã kết nối được API nhưng chưa nhận diện được cấu trúc '
          'số liệu. Cần đối chiếu JSON của adminDashboard.routes.ts.',
        );
      }
      return result;
    } on TimeoutException {
      throw const AdminDashboardException('Tải thống kê quá thời gian.');
    } on http.ClientException {
      throw const AdminDashboardException('Không kết nối được Backend.');
    }
  }
  /// Ưu tiên số liệu thống nhất từ API biểu đồ; không gọi API cũ nếu đủ.
  /// Nếu backend chưa nâng cấp hoặc API biểu đồ lỗi, giữ tương thích API cũ.
  Future<AdminDashboardSnapshot> getOverviewWithCharts(
    Future<AdminDashboardCharts> chartsFuture,
  ) async {
    final AdminDashboardCharts charts;
    try {
      charts = await chartsFuture;
    } catch (_) {
      return getOverview();
    }

    final data = charts.overview;
    if (data != null && data.totalUsers != null &&
        data.totalCandidates != null && data.totalRecruiters != null &&
        data.totalCompanies != null && data.totalJobs != null &&
        data.publishedJobs != null && data.totalApplications != null &&
        data.totalReports != null && data.pendingReports != null) {
      return data;
    }

    // Tương thích với API biểu đồ ở bước 16D.7H chưa có overview.
    AdminDashboardSnapshot? legacy;
    try {
      legacy = await getOverview();
    } catch (_) {
      // Các nhóm thống kê biểu đồ vẫn dùng được nếu API cũ bị lỗi.
    }
    int sum(Map<String, int> values) =>
        values.values.fold<int>(0, (total, value) => total + value);

    return AdminDashboardSnapshot(
      totalUsers: sum(charts.accountsByRole),
      totalCandidates: charts.accountsByRole['candidate'] ?? 0,
      totalRecruiters: charts.accountsByRole['recruiter'] ?? 0,
      totalCompanies: data?.totalCompanies ?? legacy?.totalCompanies,
      totalJobs: sum(charts.jobsByStatus),
      publishedJobs: charts.jobsByStatus['published'] ?? 0,
      totalApplications: data?.totalApplications ?? legacy?.totalApplications,
      totalReports: sum(charts.reportsByStatus),
      pendingReports: charts.reportsByStatus['pending'] ?? 0,
    );
  }

  Future<AdminDashboardCharts> getCharts() async {
    try {
      final response = await http.get(
        ApiConfig.uri('/api/admin/dashboard/charts'),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 25));
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map) {
        throw const AdminDashboardException('Dữ liệu biểu đồ không hợp lệ.');
      }
      if (response.statusCode != 200 || decoded['success'] != true) {
        throw AdminDashboardException(
          decoded['message']?.toString() ?? 'Không tải được biểu đồ (HTTP ${response.statusCode}).',
        );
      }
      final data = decoded['data'];
      if (data is! Map) throw const FormatException('Thiếu dữ liệu biểu đồ');
      return AdminDashboardCharts.fromJson(Map<String, dynamic>.from(data));
    } on TimeoutException {
      throw const AdminDashboardException('Tải biểu đồ quá thời gian.');
    } on http.ClientException {
      throw const AdminDashboardException('Không kết nối được Backend.');
    } on FormatException {
      throw const AdminDashboardException('API trả dữ liệu biểu đồ không hợp lệ.');
    }
  }
}

class AdminDashboardMonth {
  final String month;
  final int jobs;
  final int applications;
  const AdminDashboardMonth(this.month, this.jobs, this.applications);
}

class AdminDashboardCharts {
  final Map<String, int> accountsByRole;
  final Map<String, int> jobsByStatus;
  final Map<String, int> reportsByStatus;
  final List<AdminDashboardMonth> months;
  final DateTime? generatedAt;
  final AdminDashboardSnapshot? overview;

  const AdminDashboardCharts({
    required this.accountsByRole,
    required this.jobsByStatus,
    required this.reportsByStatus,
    required this.months,
    required this.generatedAt,
    this.overview,
  });

  factory AdminDashboardCharts.fromJson(Map<String, dynamic> json) {
    int count(dynamic raw) {
      if (raw is int && raw >= 0) return raw;
      throw const FormatException('Số liệu không hợp lệ');
    }
    Map<String, int> group(dynamic raw) {
      if (raw is! Map) throw const FormatException('Thiếu nhóm thống kê');
      return raw.map((key, value) => MapEntry(key.toString(), count(value)));
    }
    final rawMonths = json['months'];
    if (rawMonths is! List || rawMonths.length != 6) {
      throw const FormatException('Thiếu dữ liệu theo tháng');
    }
    final months = rawMonths.map((raw) {
      if (raw is! Map || raw['month'] is! String ||
          !RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(raw['month'] as String)) {
        throw const FormatException('Tháng không hợp lệ');
      }
      return AdminDashboardMonth(raw['month'] as String, count(raw['jobs']), count(raw['applications']));
    }).toList();
    final rawOverview = json['overview'];
    return AdminDashboardCharts(
      overview: rawOverview is Map
          ? AdminDashboardSnapshot.fromResponse(Map<String, dynamic>.from(rawOverview))
          : null,
      accountsByRole: group(json['accountsByRole']),
      jobsByStatus: group(json['jobsByStatus']),
      reportsByStatus: group(json['reportsByStatus']),
      months: months,
      generatedAt: DateTime.tryParse(json['generatedAt']?.toString() ?? ''),
    );
  }
}
