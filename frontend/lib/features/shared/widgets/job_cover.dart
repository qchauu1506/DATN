import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../data/job_cover_api.dart';

/// 204 = tin không có ảnh. Không dành chỗ khi không có ảnh hoặc tải lỗi.
class JobCover extends StatefulWidget {
  final String jobId;
  final Object? revision;
  final double height;
  final double radius;
  const JobCover({
    super.key,
    required this.jobId,
    this.revision,
    this.height = 94,
    this.radius = 12,
  });
  @override
  State<JobCover> createState() => _JobCoverState();
}

class _JobCoverState extends State<JobCover> {
  final _api = JobCoverApi();
  late Future<Uint8List?> _future;
  Future<Uint8List?> _load() async {
    if (widget.jobId.isEmpty) return null;
    try {
      return await _api.getCover(widget.jobId);
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant JobCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.jobId != widget.jobId ||
        !identical(oldWidget.revision, widget.revision)) {
      _future = _load();
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: _future,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done || !snap.hasData) {
        return const SizedBox.shrink();
      }
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(widget.radius),
          child: Image.memory(
            snap.data!,
            width: double.infinity,
            height: widget.height,
            fit: BoxFit.cover,
            alignment: Alignment.center,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
        ),
      );
    },
  );
}
