import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../data/saved_jobs_controller.dart';

class SavedJobButton extends StatelessWidget {
  final SavedJobsController controller;
  final String jobId;
  const SavedJobButton({super.key, required this.controller, required this.jobId});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final saved = controller.contains(jobId);
      final busy = controller.loading || controller.busy(jobId);
      return IconButton(
        tooltip: saved ? 'Bỏ lưu việc làm' : 'Lưu việc làm',
        color: AppColors.blue,
        style: IconButton.styleFrom(backgroundColor: saved ? AppColors.lightBlue : Colors.transparent),
        onPressed: busy || jobId.isEmpty ? null : () async {
          try { await controller.toggle(jobId); }
          catch (error) {
            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
          }
        },
        icon: controller.busy(jobId)
            ? const SizedBox.square(dimension: 19, child: CircularProgressIndicator(strokeWidth: 2))
            : Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, size: 23),
      );
    },
  );
}
