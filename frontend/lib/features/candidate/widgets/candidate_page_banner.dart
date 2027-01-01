import 'package:flutter/material.dart';
import '../../../core/widgets/salio_banner.dart';

class CandidatePageBanner extends StatelessWidget {
  final String imagePath;
  final String eyebrow;
  final String title;
  final String subtitle;
  final IconData icon;
  final String metric;
  final String metricLabel;
  final String secondary;
  final VoidCallback onRefresh;

  const CandidatePageBanner({
    super.key,
    required this.imagePath,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.metric,
    required this.metricLabel,
    required this.secondary,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 1050;

        final summary = Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .15),
            border: Border.all(
              color: Colors.white.withValues(alpha: .22),
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Colors.white, size: 24),
              const SizedBox(height: 8),
              Text(
                metric,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                metricLabel,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                secondary,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ],
          ),
        );

        return SalioBanner(
          imagePath: imagePath,
          eyebrow: eyebrow,
          title: title,
          subtitle: subtitle,
          actions: const [],
          trailing: SizedBox(
            width: wide ? 225 : double.infinity,
            child: summary,
          ),
        );
      },
    );
  }
}