import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

// =======================================
// 1. RESPONSIVE PAGE CONTENT
// =======================================

class AiPageBody extends StatelessWidget {
  const AiPageBody({
    super.key,
    required this.child,
    this.maxWidth = 1100,
    this.header,
  });

  final Widget child;
  final double maxWidth;
  final AppBar? header;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 700;

          return SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: wide ? 32 : 16,
              vertical: 20,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (header != null) ...[
                        Row(
                          children: [
                            TextButton.icon(
                              onPressed: header!.leading is IconButton
                                  ? (header!.leading as IconButton).onPressed
                                  : () => Navigator.of(context).maybePop(),
                              icon: const Icon(Icons.arrow_back_rounded),
                              label: const Text('Quay lại'),
                            ),
                            const Spacer(),
                            ...?header!.actions,
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (header!.title != null)
                          DefaultTextStyle(
                            style: Theme.of(context).textTheme.titleLarge!,
                            child: header!.title!,
                          ),
                        const SizedBox(height: 16),
                      ],
                      child,
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// =======================================
// 2. COMMON CARD
// =======================================

class AiCard extends StatelessWidget {
  const AiCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color = Colors.white,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

// =======================================
// 3. SECTION TITLE
// =======================================

class AiSectionTitle extends StatelessWidget {
  const AiSectionTitle({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (icon != null) ...[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.lightBlue,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppColors.blue, size: 22),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.navy,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle!,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// =======================================
// 4. SCORE HELPERS
// =======================================

double aiSafeScore(num score) {
  if (!score.isFinite) {
    return 0;
  }

  return score.clamp(0, 100).toDouble();
}

String aiFormatScore(num score) {
  final value = aiSafeScore(score);

  if (value == value.roundToDouble()) {
    return value.toInt().toString();
  }

  return value.toStringAsFixed(1);
}

Color aiScoreColor(num score) {
  final value = aiSafeScore(score);

  if (value >= 75) {
    return AppColors.green;
  }

  if (value >= 50) {
    return AppColors.blue;
  }

  if (value >= 30) {
    return const Color(0xFFC18A32);
  }

  return const Color(0xFFCB5353);
}

String aiScoreLabel(num score, {bool matching = false}) {
  final value = aiSafeScore(score);

  if (matching) {
    if (value >= 90) {
      return 'Mức độ phù hợp rất cao';
    }

    if (value >= 75) {
      return 'Mức độ phù hợp tốt';
    }

    if (value >= 60) {
      return 'Khá phù hợp';
    }

    if (value >= 40) {
      return 'Phù hợp một phần';
    }

    return 'Mức độ phù hợp thấp';
  }

  if (value >= 90) {
    return 'Rất tốt';
  }

  if (value >= 75) {
    return 'Tốt';
  }

  if (value >= 60) {
    return 'Khá';
  }

  if (value >= 40) {
    return 'Cần cải thiện';
  }

  return 'Cần luyện tập thêm';
}

// =======================================
// 5. SCORE RING
// =======================================

class AiScoreRing extends StatelessWidget {
  const AiScoreRing({
    super.key,
    required this.score,
    this.size = 112,
    this.matching = false,
  });

  final num score;
  final double size;
  final bool matching;

  @override
  Widget build(BuildContext context) {
    final value = aiSafeScore(score);
    final color = aiScoreColor(value);

    return Semantics(
      label:
          'Điểm ${aiFormatScore(value)} '
          'trên 100',
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: CircularProgressIndicator(
                value: value / 100,
                strokeWidth: 9,
                backgroundColor: AppColors.lightBlue,
                color: color,
                strokeCap: StrokeCap.round,
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  aiFormatScore(value),
                  style: TextStyle(
                    color: AppColors.navy,
                    fontSize: size * 0.26,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  matching ? '%' : '/ 100',
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// =======================================
// 6. SCORE SUMMARY CARD
// =======================================

class AiScoreSummary extends StatelessWidget {
  const AiScoreSummary({
    super.key,
    required this.score,
    required this.title,
    this.subtitle,
    this.matching = false,
    this.cached = false,
  });

  final num score;
  final String title;
  final String? subtitle;
  final bool matching;
  final bool cached;

  @override
  Widget build(BuildContext context) {
    return AiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          if (subtitle != null) ...[const SizedBox(height: 6), Text(subtitle!)],
          const SizedBox(height: 18),
          const Divider(color: AppColors.border),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, constraints) {
              final ring = AiScoreRing(score: score, matching: matching);

              final description = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    matching ? 'Mức độ phù hợp' : 'Kết quả luyện tập',
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    aiScoreLabel(score, matching: matching),
                    style: TextStyle(
                      color: aiScoreColor(score),
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Đánh giá dựa trên nội dung '
                    'và tiêu chí chuyên môn.',
                  ),
                ],
              );

              if (constraints.maxWidth < 300) {
                return Column(
                  children: [ring, const SizedBox(height: 16), description],
                );
              }

              return Row(
                children: [
                  ring,
                  const SizedBox(width: 20),
                  Expanded(child: description),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

// =======================================
// 7. BULLET LIST
// =======================================

class AiBulletList extends StatelessWidget {
  const AiBulletList({
    super.key,
    required this.items,
    this.color = AppColors.blue,
    this.emptyMessage = 'Chưa có thông tin đánh giá.',
  });

  final List<String> items;
  final Color color;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    final values = items.where((item) => item.trim().isNotEmpty).toList();

    if (values.isEmpty) {
      return Text(emptyMessage);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < values.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == values.length - 1 ? 0 : 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    values[i],
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 14,
                      height: 1.6,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

// =======================================
// 8. EXPANDABLE SECTION
// =======================================

class AiExpandableSection extends StatelessWidget {
  const AiExpandableSection({
    super.key,
    required this.title,
    required this.child,
    this.initiallyExpanded = false,
  });

  final String title;
  final Widget child;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    return AiCard(
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          maintainState: true,
          tilePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
          childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          title: Text(
            title,
            style: const TextStyle(
              color: AppColors.navy,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
          iconColor: AppColors.navy,
          collapsedIconColor: AppColors.muted,
          children: [
            const Divider(color: AppColors.border, height: 1),
            const SizedBox(height: 16),
            Align(alignment: Alignment.centerLeft, child: child),
          ],
        ),
      ),
    );
  }
}

// =======================================
// 9. INFORMATION NOTICE
// =======================================

class AiInfoNotice extends StatelessWidget {
  const AiInfoNotice({
    super.key,
    required this.message,
    this.icon = Icons.info_outline_rounded,
  });

  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.lightBlue,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.blue),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.navy,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =======================================
// 10. LOADING STATE
// =======================================

class AiLoadingState extends StatelessWidget {
  const AiLoadingState({
    super.key,
    this.title = 'Đang xử lý...',
    this.message = 'Vui lòng chờ trong giây lát.',
  });

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return AiCard(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: Column(
        children: [
          const SizedBox(
            width: 42,
            height: 42,
            child: CircularProgressIndicator(
              color: AppColors.blue,
              strokeWidth: 3,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.navy,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

// =======================================
// 11. EMPTY STATE
// =======================================

class AiEmptyState extends StatelessWidget {
  const AiEmptyState({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.history_rounded,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return AiCard(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: const BoxDecoration(
              color: AppColors.lightBlue,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.blue, size: 32),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.navy,
              fontWeight: FontWeight.w700,
              fontSize: 17,
            ),
          ),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 20),
            FilledButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

// =======================================
// 12. ERROR STATE
// =======================================

class AiErrorState extends StatelessWidget {
  const AiErrorState({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return AiCard(
      child: Column(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: Color(0xFFCB5353),
            size: 36,
          ),
          const SizedBox(height: 12),
          const Text(
            'Không thể xử lý yêu cầu',
            style: TextStyle(
              color: AppColors.navy,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Thử lại'),
            ),
          ],
        ],
      ),
    );
  }
}

// =======================================
// 13. CONSENT DIALOG
// =======================================

const aiDisclaimer =
    'AI chỉ mang tính chất tham khảo và không thể thay thế quyết định của con người.';

class AiOpenSection extends StatelessWidget {
  const AiOpenSection({super.key, required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) => AiCard(
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AiSectionTitle(title: title),
        const SizedBox(height: 16),
        child,
      ],
    ),
  );
}

// =======================================
// 14. CONFIRM NEW QUESTION SET
// =======================================

Future<bool> confirmNewAiQuestions(
  BuildContext context, {
  bool unfinished = false,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text('Tạo bộ câu hỏi mới?'),
        content: Text(
          unfinished
              ? 'Bài luyện tập hiện tại chưa '
                    'hoàn thành. Bạn vẫn có thể '
                    'mở lại bài cũ trong lịch sử '
                    'sau khi tạo bộ câu hỏi mới.'
              : 'Hệ thống sẽ tạo 5 câu hỏi '
                    'mới. Các bộ câu hỏi trước '
                    'đó vẫn được giữ trong lịch sử.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop(false);
            },
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(dialogContext).pop(true);
            },
            child: const Text('Tạo bộ mới'),
          ),
        ],
      );
    },
  );

  return confirmed == true;
}

// =======================================
// 15. DATA HELPERS
// =======================================

Map<String, dynamic> aiMap(dynamic value) {
  if (value is Map<String, dynamic>) {
    return value;
  }

  if (value is Map) {
    return value.map((key, value) => MapEntry(key.toString(), value));
  }

  return <String, dynamic>{};
}

List<Map<String, dynamic>> aiMapList(dynamic value) {
  if (value is! List) {
    return [];
  }

  return value.whereType<Map>().map(aiMap).toList();
}

List<String> aiStringList(dynamic value) {
  if (value is! List) {
    return [];
  }

  return value
      .whereType<String>()
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty)
      .toList();
}

String aiText(dynamic value, {String fallback = ''}) {
  if (value == null) {
    return fallback;
  }

  final text = value.toString().trim();

  return text.isEmpty ? fallback : text;
}

String aiFormatDate(dynamic value) {
  final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();

  if (date == null) {
    return 'Không rõ thời gian';
  }

  String twoDigits(int number) {
    return number.toString().padLeft(2, '0');
  }

  return '${twoDigits(date.day)}/'
      '${twoDigits(date.month)}/'
      '${date.year} · '
      '${twoDigits(date.hour)}:'
      '${twoDigits(date.minute)}';
}

// =======================================
// 16. STATUS CHIP
// =======================================

class AiStatusChip extends StatelessWidget {
  const AiStatusChip({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final String label;
    final Color color;

    switch (status) {
      case 'completed':
        label = 'Đã hoàn thành';
        color = AppColors.green;
        break;

      case 'evaluating':
        label = 'Đang chấm điểm';
        color = AppColors.blue;
        break;

      case 'in_progress':
        label = 'Đang luyện tập';
        color = const Color(0xFFC18A32);
        break;

      default:
        label = 'Chưa xác định';
        color = AppColors.muted;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class AiCareerBanner extends StatelessWidget {
  const AiCareerBanner({
    super.key,
    required this.title,
    required this.description,
    required this.imagePath,
    this.eyebrow = 'PHÁT TRIỂN NGHỀ NGHIỆP',
  });

  final String title;
  final String description;
  final String imagePath;
  final String eyebrow;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 650;

        return ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Container(
            constraints: BoxConstraints(minHeight: wide ? 220 : 240),
            color: AppColors.navy,
            child: Stack(
              children: [
                Positioned.fill(
                  child: Image.asset(
                    imagePath,
                    fit: BoxFit.cover,
                    alignment: Alignment.centerRight,
                    errorBuilder: (_, _, _) {
                      return const ColoredBox(color: AppColors.navy);
                    },
                  ),
                ),

                // Lớp phủ giúp chữ dễ đọc trên ảnh.
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          AppColors.navy.withValues(alpha: 0.97),
                          AppColors.navy.withValues(alpha: wide ? 0.75 : 0.90),
                          AppColors.navy.withValues(alpha: wide ? 0.12 : 0.55),
                        ],
                        stops: const [0, 0.48, 1],
                      ),
                    ),
                  ),
                ),

                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: wide ? 32 : 22,
                    vertical: 30,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: wide ? 490 : 340),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          eyebrow,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.78),
                            fontSize: 10,
                            letterSpacing: 1.6,
                            fontWeight: FontWeight.w600,
                          ),
                        ),

                        const SizedBox(height: 14),

                        Text(
                          title,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: wide ? 32 : 26,
                            height: 1.2,
                            fontWeight: FontWeight.w800,
                          ),
                        ),

                        const SizedBox(height: 12),

                        Text(
                          description,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.88),
                            fontSize: 14,
                            height: 1.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
