
class RecruiterJob {
  final String id;
  final String title;
  final String location;
  final String status;
  final String categoryId;

  final String description;
  final String requirements;
  final String benefits;

  final String workplaceType;
  final String employmentType;
  final String experienceLevel;

  final double? salaryMin;
  final double? salaryMax;
  final bool salaryNegotiable;

  final int hiringCount;
  final DateTime? applicationDeadline;
  final DateTime? createdAt;
  final bool expiredFromApi;
  

  const RecruiterJob({
    required this.id,
    required this.title,
    required this.location,
    required this.status,
    required this.categoryId,
    required this.description,
    required this.hiringCount,
    required this.applicationDeadline,
    required this.createdAt,
    required this.expiredFromApi,
    this.requirements = '',
    this.benefits = '',
    this.workplaceType = '',
    this.employmentType = '',
    this.experienceLevel = '',
    this.salaryMin,
    this.salaryMax,
    this.salaryNegotiable = false,
    
  });

  static String _string(dynamic value) =>
      value?.toString() ?? '';

  static int _int(dynamic value) {
    if (value is num) return value.toInt();

    return int.tryParse(
          value?.toString() ?? '',
        ) ??
        0;
  }

  static double? _double(dynamic value) {
    if (value == null) return null;

    if (value is num) return value.toDouble();

    return double.tryParse(value.toString());
  }

  static DateTime? _date(dynamic value) {
    if (value == null) return null;

    return DateTime.tryParse(value.toString());
  }

  factory RecruiterJob.fromJson(
    Map<String, dynamic> json,
  ) {
    return RecruiterJob(
      id: _string(json['id'] ?? json['_id']),
      title: _string(json['title']),
      location: _string(json['location']),
      status: _string(json['status']),
      categoryId: _string(json['categoryId']),
      description: _string(json['description']),
      requirements: _string(json['requirements']),
      benefits: _string(json['benefits']),
      workplaceType: _string(json['workplaceType']),
      employmentType: _string(json['employmentType']),
      experienceLevel: _string(json['experienceLevel']),
      salaryMin: _double(json['salaryMin']),
      salaryMax: _double(json['salaryMax']),
      salaryNegotiable:
          json['salaryNegotiable'] == true,
      hiringCount: _int(json['hiringCount']),
      applicationDeadline: _date(
        json['applicationDeadline'],
      ),
      createdAt: _date(json['createdAt']),
      expiredFromApi: json['isExpired'] == true,
    );
  }

  bool get isExpired {
    final deadline = applicationDeadline;

    return expiredFromApi ||
        (deadline != null &&
            !deadline.isAfter(DateTime.now()));
  }

  String get statusLabel {
    switch (status) {
      case 'draft':
        return 'Bản nháp';
      case 'published':
        return 'Đang tuyển';
      case 'closed':
        return 'Đã đóng';
      default:
        return status.isEmpty
            ? 'Không xác định'
            : status;
    }
  }

  String get deadlineText {
    final value = applicationDeadline;

    if (value == null) return 'Chưa có hạn';

    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');

    return '$day/$month/${value.year}';
  }
}

class RecruiterJobPage {
  final List<RecruiterJob> jobs;
  final int total;
  final int totalPages;

  const RecruiterJobPage({
    required this.jobs,
    required this.total,
    required this.totalPages,
  });
}
