import 'dart:typed_data';
import '../../shared/data/job_cover_api.dart';
import 'package:flutter/material.dart';
import '../../../core/widgets/role_top_nav.dart';

/// Banner dùng chung cho cả sáu tab Recruiter.
/// Chỉ ảnh full ngang; chữ căn trái với khoảng lùi responsive.
class RecruiterPageBanner extends StatelessWidget {
  final String title, subtitle, imagePath;
  final String eyebrow;
  final List<Widget> actions;
  final Widget? trailing;
  final double mobileMinHeight;
  final double mobileTitleSize;
  final double mobilePadding;

  const RecruiterPageBanner({
    super.key,
    required this.title,
    required this.subtitle,
    required this.imagePath,
    this.eyebrow = 'SALIO  /  KHÔNG GIAN TUYỂN DỤNG',
    this.actions = const [],
    this.trailing,
    this.mobileMinHeight = 210,
    this.mobileTitleSize = 28,
    this.mobilePadding = 20,
  });

  @override
  Widget build(BuildContext context) {
    final wide = RoleTopNav.useTopNav(context);
    return LayoutBuilder(builder: (context, box) {
      // Ví dụ: 1440px -> 86px, 1920px -> 115px.
      final inset = wide
          ? (box.maxWidth * .06).clamp(48.0, 120.0).toDouble()
          : mobilePadding;
      final titleSize = wide
          ? (box.maxWidth * .030).clamp(36.0, 44.0).toDouble()
          : mobileTitleSize;
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final inlineTrailing = wide && box.maxWidth >= 1050 && scale <= 1.3;

      final content = ConstrainedBox(
        constraints: BoxConstraints(maxWidth: wide ? 780 : double.infinity),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(eyebrow, style: TextStyle(
              color: Colors.white.withValues(alpha: .88),
              fontSize: wide ? 14 : 11,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w800,
              height: 1.2,
            )),
            SizedBox(height: wide ? 15 : 12),
            Text(title, style: TextStyle(
              color: Colors.white,
              fontSize: titleSize,
              fontWeight: FontWeight.w800,
              height: 1.14,
            )),
            SizedBox(height: wide ? 12 : 10),
            Text(subtitle, style: TextStyle(
              color: Colors.white.withValues(alpha: .95),
              fontSize: wide ? 17 : 14,
              fontWeight: FontWeight.w500,
              height: 1.5,
            )),
            if (actions.isNotEmpty) ...[
              SizedBox(height: wide ? 22 : 18),
              Wrap(
                spacing: 12,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: actions,
              ),
            ],
          ],
        ),
      );

      return ClipRRect(
        borderRadius: BorderRadius.circular(wide ? 0 : 22),
        child: Stack(children: [
          Positioned.fill(child: Image.asset(
            imagePath,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF334C85)),
          )),
          const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Color(0xE6192D55), Color(0xB3293F7D), Color(0x80354B78)],
            ),
          ))),
          Container(
            width: double.infinity,
            constraints: BoxConstraints(minHeight: wide ? 320 : mobileMinHeight),
            padding: EdgeInsets.symmetric(horizontal: inset, vertical: wide ? 32 : mobilePadding),
            alignment: Alignment.centerLeft,
            child: inlineTrailing && trailing != null
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(flex: 3, child: Align(alignment: Alignment.centerLeft, child: content)),
                      const SizedBox(width: 24),
                      Flexible(child: Align(alignment: Alignment.centerRight, child: trailing!)),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      content,
                      if (trailing != null) ...[const SizedBox(height: 18), trailing!],
                    ],
                  ),
          ),
        ]),
      );
    });
  }
}

/// Banner full chiều ngang trên web; nội dung vẫn căn giữa 1120px.
/// Widget không tạo ScrollView riêng để giữ nguyên cuộn của màn hình cha.
class RecruiterPageLayout extends StatelessWidget {
  final Widget banner;
  final List<Widget> children;
  final double gap;

  const RecruiterPageLayout({
    super.key,
    required this.banner,
    required this.children,
    this.gap = 20,
  });

  static bool isWide(BuildContext context) =>
      RoleTopNav.useTopNav(context);

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        banner,
        SizedBox(height: gap),
        Padding(
          padding: wide
              ? const EdgeInsets.symmetric(horizontal: 18)
              : EdgeInsets.zero,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: children,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Bảng giãn hết khung trên web, cuộn ngang khi màn hình hẹp.
class RecruiterWideTable extends StatelessWidget {
  final Widget child;
  const RecruiterWideTable({super.key, required this.child});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) =>
    SizedBox(width: double.infinity, child: DecoratedBox(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE1EAF4))),
      child: Padding(padding: const EdgeInsets.all(1), child: ClipRRect(borderRadius: BorderRadius.circular(17), child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(constraints: BoxConstraints(minWidth: (box.maxWidth - 2).clamp(0.0, double.infinity).toDouble()), child: child),
      ))),
    )));
}

/// Dùng API ảnh riêng của chủ tin, kể cả tin nháp/đã đóng.
class RecruiterJobCover extends StatefulWidget {
  final String jobId, accessToken;
  final Object? revision;
  final double height;
  const RecruiterJobCover({super.key, required this.jobId, required this.accessToken, this.revision, this.height = 110});
  @override
  State<RecruiterJobCover> createState() => _RecruiterJobCoverState();
}
class _RecruiterJobCoverState extends State<RecruiterJobCover> {
  late Future<Uint8List?> _future;
  Future<Uint8List?> _load() async {
    try { return await JobCoverApi().getCover(widget.jobId, token: widget.accessToken); }
    catch (_) { return null; }
  }
  @override
  void initState() { super.initState(); _future = _load(); }
  @override
  void didUpdateWidget(covariant RecruiterJobCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.jobId != widget.jobId || oldWidget.accessToken != widget.accessToken || !identical(oldWidget.revision, widget.revision)) _future = _load();
  }
  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(future: _future, builder: (context, snap) {
    if (snap.connectionState != ConnectionState.done || !snap.hasData) return const SizedBox.shrink();
    return Padding(padding: const EdgeInsets.only(bottom: 14), child: ClipRRect(borderRadius: BorderRadius.circular(13), child: Image.memory(snap.data!, width: double.infinity, height: widget.height, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink())));
  });
}
