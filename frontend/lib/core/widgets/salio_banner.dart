import 'package:flutter/material.dart';
import 'role_top_nav.dart';

/// Chỉ banner tràn ngang; phần nội dung trang giữ giới hạn riêng.
class SalioBanner extends StatelessWidget {
  final String eyebrow, title, subtitle;
  final String? imagePath;
  final ImageProvider? image;
  final bool pastel;
  final Color accent;
  final List<Widget> actions;
  final Widget? trailing;
  final double mobileMinHeight;
  final double mobilePadding;
  final double mobileTitleSize;
  final bool? fullWidth;
  final bool compactDetail;

  const SalioBanner({super.key, required this.eyebrow, required this.title,
    required this.subtitle, this.imagePath, this.image, this.pastel = false,
    this.accent = const Color(0xFF7566C6), this.actions = const [],
    this.trailing, this.mobileMinHeight = 210, this.mobilePadding = 20,
    this.mobileTitleSize = 27, this.fullWidth, this.compactDetail = false});

  static double webInset(double width) => (width * .06).clamp(48.0, 120.0).toDouble();
  static double webTitle(double width) => (width * .030).clamp(36.0, 44.0).toDouble();

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
    final wide = !compactDetail && (fullWidth ?? RoleTopNav.useTopNav(context));
    final compactRow = compactDetail && box.maxWidth >= 760;
    final ink = pastel ? const Color(0xFF24365A) : Colors.white;
    final sub = pastel ? const Color(0xFF495C78) : const Color(0xFFF1F5FF);
    final kicker = pastel ? const Color(0xFF55469A) : const Color(0xFFE3EAFF);
    final provider = image ?? (imagePath == null ? null : AssetImage(imagePath!));
    final heading = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: wide ? 780 : double.infinity),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(eyebrow, style: TextStyle(color: kicker, fontSize: wide ? 14 : 11, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
        SizedBox(height: wide ? 15 : 10),
        Text(title, style: TextStyle(color: ink, fontSize: wide ? webTitle(box.maxWidth) : mobileTitleSize, fontWeight: FontWeight.w800, height: 1.14)),
        SizedBox(height: wide ? 12 : 10),
        Text(subtitle, style: TextStyle(color: sub, fontSize: wide ? 17 : 14, fontWeight: FontWeight.w500, height: 1.5)),
        if (actions.isNotEmpty) ...[SizedBox(height: wide ? 22 : 16), Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: actions)],
      ]),
    );
    final inline = (compactRow || (wide && box.maxWidth >= 1050)) && MediaQuery.textScalerOf(context).scale(14) / 14 <= 1.3;
    return ClipRRect(borderRadius: BorderRadius.circular(wide ? 0 : 22), child: Stack(children: [
      Positioned.fill(child: ColoredBox(color: pastel ? const Color(0xFFD9E1F9) : const Color(0xFF344E82))),
      if (provider != null) Positioned.fill(child: Image(image: provider, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink())),
      Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
        begin: Alignment.centerLeft, end: Alignment.centerRight,
        colors: pastel ? [const Color(0xF0E4DFFB), const Color(0xDEDBE7FA), const Color(0xA8C6D7EF)]
          : const [Color(0xE6192D55), Color(0xB3293F7D), Color(0x80354B78)],
      )))),
      Container(width: double.infinity, constraints: BoxConstraints(minHeight: wide ? 320 : mobileMinHeight),
        padding: EdgeInsets.symmetric(horizontal: wide ? webInset(box.maxWidth) : mobilePadding, vertical: wide ? 32 : mobilePadding),
        alignment: Alignment.centerLeft,
        child: inline && trailing != null
          ? Row(children: [Expanded(flex: 3, child: Align(alignment: Alignment.centerLeft, child: heading)), const SizedBox(width: 24), Flexible(child: Align(alignment: Alignment.centerRight, child: trailing!))])
          : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [heading, if (trailing != null) ...[const SizedBox(height: 18), trailing!]]),
      ),
    ]));
  });
}

/// Trả về banner có lề cũ ở mobile, tràn ngang ở màn hình rộng.
class SalioBannerSlot extends StatelessWidget {
  final Widget child;
  final double mobilePadding;
  const SalioBannerSlot({super.key, required this.child, this.mobilePadding = 20});
  @override
  Widget build(BuildContext context) => Padding(
    padding: RoleTopNav.useTopNav(context) ? EdgeInsets.zero : EdgeInsets.fromLTRB(mobilePadding, mobilePadding, mobilePadding, 0),
    child: child,
  );
}

/// Dùng bên trong scroll view, không tự tạo thêm scroll dọc.
class SalioContent extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final EdgeInsets padding;
  const SalioContent({super.key, required this.child, this.maxWidth = 1120,
    this.padding = const EdgeInsets.fromLTRB(20, 18, 20, 24)});
  @override
  Widget build(BuildContext context) => Padding(padding: padding,
    child: Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth),
      child: SizedBox(width: double.infinity, child: child))));
}

/// Đặt minWidth vào chính DataTable thay vì chỉ tô nền khung ngoài.
class SalioWideTable extends StatelessWidget {
  final Widget child;
  const SalioWideTable({super.key, required this.child});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: ConstrainedBox(constraints: BoxConstraints(minWidth: box.maxWidth), child: child),
  ));
}
