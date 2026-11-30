
class CvModel {
  final String id;
  final String title;
  final String fileName;
  final DateTime? createdAt;

  const CvModel({
    required this.id,
    required this.title,
    required this.fileName,
    required this.createdAt,
  });

  factory CvModel.fromJson(dynamic value) {
    if (value is! Map) {
      throw const FormatException(
        'Dữ liệu CV không hợp lệ.',
      );
    }

    final json = Map<String, dynamic>.from(value);

    String read(dynamic value) =>
        value?.toString() ?? '';

    final id = read(json['id'] ?? json['_id']);

    if (id.isEmpty) {
      throw const FormatException(
        'CV không có mã định danh.',
      );
    }

    DateTime? createdAt;

    final rawDate =
        json['createdAt'] ?? json['uploadedAt'];

    if (rawDate != null) {
      createdAt = DateTime.tryParse(
        rawDate.toString(),
      );
    }

    final fileName = read(
      json['originalName'] ??
          json['fileName'] ??
          json['filename'],
    );

    final title = read(json['title']).trim();

    return CvModel(
      id: id,
      title: title.isNotEmpty
          ? title
          : fileName.isNotEmpty
              ? fileName
              : 'CV chưa đặt tên',
      fileName: fileName,
      createdAt: createdAt,
    );
  }

  String get uploadedDate {
    if (createdAt == null) {
      return 'Chưa có ngày tải lên';
    }

    final d = createdAt!.toLocal();

    String two(int n) =>
        n.toString().padLeft(2, '0');

    return '${two(d.day)}/'
        '${two(d.month)}/'
        '${d.year}';
  }
}
