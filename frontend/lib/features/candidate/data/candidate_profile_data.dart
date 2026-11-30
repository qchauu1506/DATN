
class CandidateProfileData {
  final String fullName;
  final String contactEmail;
  final String phone;
  final String currentLocation;
  final List<String> preferredLocations;
  final bool willingToRelocate;
  final String headline;
  final String about;
  final String portfolioUrl;
  final List<String> skills;
  final List<Map<String, dynamic>> education;
  final List<Map<String, dynamic>> experience;

  const CandidateProfileData({
    required this.fullName,
    required this.contactEmail,
    required this.phone,
    required this.currentLocation,
    required this.preferredLocations,
    required this.willingToRelocate,
    required this.headline,
    required this.about,
    required this.portfolioUrl,
    required this.skills,
    required this.education,
    required this.experience,
  });

  static String _str(dynamic v) => v?.toString() ?? '';

  static List<String> _strings(dynamic value) {
    if (value is! List) return [];
    return value
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  static List<Map<String, dynamic>> _objects(dynamic value) {
    if (value is! List) return [];
    return value
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  factory CandidateProfileData.fromApi(
    Map<String, dynamic>? response, {
    required String fallbackName,
    required String fallbackEmail,
  }) {
    dynamic raw = response?['data'];

    if (raw is Map && raw['profile'] is Map) {
      raw = raw['profile'];
    } else if (raw is Map && raw['candidateProfile'] is Map) {
      raw = raw['candidateProfile'];
    }

    final data = raw is Map
        ? Map<String, dynamic>.from(raw)
        : <String, dynamic>{};

    final currentLocation = _str(
      data['currentLocation'] ?? data['location'],
    );

    final preferred = _strings(data['preferredLocations']);

    // Tương thích hồ sơ đã tạo từ phiên bản cũ.
    if (preferred.isEmpty && currentLocation.isNotEmpty) {
      preferred.add(currentLocation);
    }

    return CandidateProfileData(
      fullName: _str(data['fullName']).trim().isNotEmpty
          ? _str(data['fullName'])
          : fallbackName,
      contactEmail: _str(data['contactEmail']).trim().isNotEmpty
          ? _str(data['contactEmail'])
          : fallbackEmail,
      phone: _str(data['phone']),
      currentLocation: currentLocation,
      preferredLocations: preferred,
      willingToRelocate: data['willingToRelocate'] == true,
      headline: _str(data['headline']),
      about: _str(data['about']),
      portfolioUrl: _str(data['portfolioUrl']),
      skills: _strings(data['skills']),
      education: _objects(data['education']),
      experience: _objects(data['experience']),
    );
  }

  Map<String, dynamic> toJson() => {
        'fullName': fullName.trim(),
        'contactEmail': contactEmail.trim(),
        'phone': phone.trim(),
        'currentLocation': currentLocation.trim(),
        'location': currentLocation.trim(),
        'preferredLocations': preferredLocations,
        'willingToRelocate': willingToRelocate,
        'headline': headline.trim(),
        'about': about.trim(),
        'portfolioUrl': portfolioUrl.trim(),
        'skills': skills,
        'education': education,
        'experience': experience,
      };
}
