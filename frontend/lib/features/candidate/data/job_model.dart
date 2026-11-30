
class JobModel {
  final String id;
  final String title;
  final String companyName;
  final String companyLogo;
  final String industry;

  final String description;
  final String requirements;
  final String benefits;
  final String location;

  final String workplaceType;
  final String employmentType;
  final String experienceLevel;

  final num? salaryMin;
  final num? salaryMax;
  final bool salaryNegotiable;

  final int hiringCount;
  final DateTime? applicationDeadline;
  final DateTime? publishedAt;

  const JobModel({
    required this.id,
    required this.title,
    required this.companyName,
    required this.companyLogo,
    required this.industry,
    required this.description,
    required this.requirements,
    required this.benefits,
    required this.location,
    required this.workplaceType,
    required this.employmentType,
    required this.experienceLevel,
    required this.salaryMin,
    required this.salaryMax,
    required this.salaryNegotiable,
    required this.hiringCount,
    required this.applicationDeadline,
    required this.publishedAt,
  });

  // ======================================
  // ĐỌC DỮ LIỆU JSON TỪ BACKEND
  // ======================================

  factory JobModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final companyRaw = json['company'];

    final company = companyRaw is Map
        ? Map<String, dynamic>.from(companyRaw)
        : <String, dynamic>{};

    String readString(
      dynamic value, [
      String fallback = '',
    ]) {
      if (value == null) return fallback;
      return value.toString();
    }

    num? readNumber(dynamic value) {
      if (value is num) return value;
      if (value is String) {
        return num.tryParse(value);
      }
      return null;
    }

    DateTime? readDate(dynamic value) {
      if (value == null) return null;
      return DateTime.tryParse(value.toString());
    }

    return JobModel(
      id: readString(
        json['id'] ?? json['_id'],
      ),
      title: readString(
        json['title'],
        'Chưa có tiêu đề',
      ),
      companyName: readString(
        company['name'],
        'Doanh nghiệp tuyển dụng',
      ),
      companyLogo: readString(company['logoUrl']),
      industry: readString(company['industry']),
      description: readString(json['description']),
      requirements: readString(json['requirements']),
      benefits: readString(json['benefits']),
      location: readString(
        json['location'],
        'Chưa cập nhật địa điểm',
      ),
      workplaceType: readString(
        json['workplaceType'],
      ),
      employmentType: readString(
        json['employmentType'],
      ),
      experienceLevel: readString(
        json['experienceLevel'],
      ),
      salaryMin: readNumber(json['salaryMin']),
      salaryMax: readNumber(json['salaryMax']),
      salaryNegotiable:
          json['salaryNegotiable'] == true,
      hiringCount: readNumber(
            json['hiringCount'],
          )?.toInt() ??
          1,
      applicationDeadline: readDate(
        json['applicationDeadline'],
      ),
      publishedAt: readDate(json['publishedAt']),
    );
  }

  // ======================================
  // NHÃN HIỂN THỊ
  // ======================================

  String get workplaceLabel {
    switch (workplaceType) {
      case 'onsite':
        return 'Tại văn phòng';
      case 'hybrid':
        return 'Linh hoạt';
      case 'remote':
        return 'Làm từ xa';
      default:
        return 'Chưa cập nhật';
    }
  }

  String get employmentLabel {
    switch (employmentType) {
      case 'full_time':
        return 'Toàn thời gian';
      case 'part_time':
        return 'Bán thời gian';
      case 'internship':
        return 'Thực tập';
      case 'contract':
        return 'Hợp đồng';
      default:
        return 'Khác';
    }
  }

  String get experienceLabel {
    switch (experienceLevel) {
      case 'intern':
        return 'Thực tập';
      case 'fresher':
        return 'Mới tốt nghiệp';
      case 'junior':
        return 'Junior';
      case 'middle':
      case 'mid':
        return 'Middle';
      case 'senior':
        return 'Senior';
      case 'lead':
        return 'Trưởng nhóm';
      default:
        return experienceLevel.isEmpty
            ? 'Không yêu cầu cụ thể'
            : experienceLevel;
    }
  }

  // ======================================
  // MỨC LƯƠNG
  // ======================================

  static String _money(num value) {
    if (value >= 1000000) {
      final million = value / 1000000;

      final number = million ==
              million.roundToDouble()
          ? million.toStringAsFixed(0)
          : million.toStringAsFixed(1);

      return '$number triệu';
    }

    final wholeNumber = value.round().toString();

    return wholeNumber.replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (match) => '${match[1]}.',
    );
  }

  String get salaryLabel {
    if (salaryNegotiable) {
      return 'Thỏa thuận';
    }

    if (salaryMin == null &&
        salaryMax == null) {
      return 'Chưa công bố';
    }

    if (salaryMin != null &&
        salaryMax != null) {
      return '${_money(salaryMin!)} – '
          '${_money(salaryMax!)} ₫';
    }

    if (salaryMin != null) {
      return 'Từ ${_money(salaryMin!)} ₫';
    }

    return 'Đến ${_money(salaryMax!)} ₫';
  }

  // ======================================
  // HẠN ỨNG TUYỂN
  // ======================================

  String get deadlineLabel {
    final deadline = applicationDeadline;

    if (deadline == null) {
      return 'Chưa cập nhật hạn';
    }

    final local = deadline.toLocal();

    String two(int number) =>
        number.toString().padLeft(2, '0');

    return '${two(local.day)}/'
        '${two(local.month)}/'
        '${local.year}';
  }
}

// ======================================
// DỮ LIỆU PHÂN TRANG
// ======================================

class JobPage {
  final List<JobModel> jobs;
  final int page;
  final int total;
  final int totalPages;

  const JobPage({
    required this.jobs,
    required this.page,
    required this.total,
    required this.totalPages,
  });

  factory JobPage.fromJson(
    Map<String, dynamic> json,
  ) {
    final rawJobs = json['jobs'];

    if (rawJobs is! List) {
      throw const FormatException(
        'Thiếu danh sách công việc.',
      );
    }

    final paginationRaw = json['pagination'];

    final pagination = paginationRaw is Map
        ? Map<String, dynamic>.from(paginationRaw)
        : <String, dynamic>{};

    int number(dynamic value, int fallback) {
      if (value is num) return value.toInt();

      return int.tryParse(
            value?.toString() ?? '',
          ) ??
          fallback;
    }

    return JobPage(
      jobs: rawJobs
          .map(
            (item) => JobModel.fromJson(
              Map<String, dynamic>.from(
                item as Map,
              ),
            ),
          )
          .toList(),
      page: number(pagination['page'], 1),
      total: number(
        pagination['total'],
        rawJobs.length,
      ),
      totalPages: number(
        pagination['totalPages'],
        1,
      ),
    );
  }
}
