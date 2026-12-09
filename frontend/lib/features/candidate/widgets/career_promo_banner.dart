import 'dart:async';

import 'package:flutter/material.dart';
import '../../../core/widgets/salio_banner.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/config/salio_assets.dart';

/// Carousel with keyboard-accessible controls and actual feature callbacks.
class CareerPromoBanner extends StatefulWidget {
  final Widget welcomeBanner;
  final double height;
  final bool edgeToEdge;
  final VoidCallback onHighSalary;
  final VoidCallback onNewest;
  final VoidCallback onOpenCv;

  const CareerPromoBanner({super.key, required this.welcomeBanner, required this.height, required this.onHighSalary, required this.onNewest, required this.onOpenCv, this.edgeToEdge = false});

  @override
  State<CareerPromoBanner> createState() => _CareerPromoBannerState();
}

class _CareerPromoBannerState extends State<CareerPromoBanner> {
  final _controller = PageController();
  Timer? _timer;
  int _index = 0;
  bool _hovering = false;
  bool _touching = false;
  bool _paused = false;
  DateTime _lastInteraction = DateTime.now();
  static const _count = 4;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 7), (_) {
      if (!mounted || !_controller.hasClients || _hovering || _touching || _paused || MediaQuery.disableAnimationsOf(context) || !TickerMode.of(context)) return;
      if (DateTime.now().difference(_lastInteraction).inSeconds < 7) return;
      _go((_index + 1) % _count, manual: false);
    });
  }

  void _go(int index, {bool manual = true}) {
    if (manual) _lastInteraction = DateTime.now();
    if (!_controller.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(index);
    } else {
      _controller.animateToPage(index, duration: const Duration(milliseconds: 430), curve: Curves.easeOutCubic);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Widget _slide({required String tag, required String title, required String description, required String button, required IconData icon, required String image, required List<Color> colors, required VoidCallback onTap}) {
    return LayoutBuilder(builder: (context, constraints) {
      final wide = widget.edgeToEdge;
      return Material(
        color: colors.first,
        borderRadius: BorderRadius.circular(widget.edgeToEdge ? 0 : 30),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
            image: DecorationImage(image: AssetImage(image), fit: BoxFit.cover,
              colorFilter: ColorFilter.mode(const Color(0xFF101C39).withValues(alpha: .56), BlendMode.srcOver),
              onError: (_, __) {}),
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: wide ? SalioBanner.webInset(constraints.maxWidth) : 20, vertical: wide ? 26 : 20),
              child: Row(children: [
                Expanded(
                  flex: 3,
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tag, style: TextStyle(color: Colors.white, fontSize: wide ? 14 : 11, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
                    const SizedBox(height: 12),
                    Text(title, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: wide ? SalioBanner.webTitle(constraints.maxWidth) : 25, height: 1.2)),
                    const SizedBox(height: 12),
                    Text(description, style: TextStyle(color: Colors.white, fontSize: wide ? 17 : 13, height: 1.5)),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: onTap,
                      style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: colors.first),
                      icon: Icon(icon, size: 18),
                      label: Text(button),
                    ),
                  ]),
                ),
                if (wide && constraints.maxWidth >= 1200) ...[
                  const SizedBox(width: 20),
                  Expanded(flex: 2, child: const SizedBox.shrink()),
                ],
              ]),
            ),
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => _hovering = true,
      onExit: (_) { _hovering = false; _lastInteraction = DateTime.now(); },
      child: Listener(
        onPointerDown: (_) => _touching = true,
        onPointerUp: (_) { _touching = false; _lastInteraction = DateTime.now(); },
        onPointerCancel: (_) { _touching = false; _lastInteraction = DateTime.now(); },
        child: Column(children: [
          SizedBox(height: widget.height, child: PageView(
            controller: _controller,
            onPageChanged: (value) => setState(() => _index = value),
            children: [
              _slide(tag: 'THU NHẬP HẤP DẪN', title: 'Bứt phá thu nhập', description: 'Khám phá các tin có khoảng lương công bố chạm mức 20 triệu VNĐ trở lên.', button: 'Xem việc làm lương cao', icon: Icons.trending_up_rounded, image: SalioAssets.salary, colors: const [Color(0xFF176D67), Color(0xFF53B59D)], onTap: widget.onHighSalary),
              widget.welcomeBanner,
              _slide(tag: 'CƠ HỘI MỚI', title: 'Đón đầu cơ hội', description: 'Khám phá các vị trí vừa đăng và còn hạn ứng tuyển.', button: 'Xem việc làm mới', icon: Icons.auto_awesome_rounded, image: SalioAssets.newest, colors: const [Color(0xFF405CB4), Color(0xFF839DE9)], onTap: widget.onNewest),
              _slide(tag: 'HỒ SƠ CỦA BẠN', title: 'CV sẵn sàng, cơ hội rộng mở', description: 'Cập nhật CV của bạn để chủ động ứng tuyển khi tìm thấy công việc phù hợp.', button: 'Quản lý CV', icon: Icons.description_outlined, image: SalioAssets.cv, colors: const [Color(0xFF7455A3), Color(0xFFA18BCC)], onTap: widget.onOpenCv),
            ],
          )),
          const SizedBox(height: 5),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton(tooltip: 'Banner trước', onPressed: () => _go((_index + _count - 1) % _count), icon: const Icon(Icons.chevron_left_rounded, color: AppColors.blue)),
            for (int i = 0; i < _count; i++)
              Semantics(button: true, selected: i == _index, label: 'Banner ${i + 1}', child: InkWell(
                onTap: () => _go(i), borderRadius: BorderRadius.circular(12), child: Padding(padding: const EdgeInsets.all(5), child: AnimatedContainer(duration: const Duration(milliseconds: 180), width: i == _index ? 23 : 8, height: 8, decoration: BoxDecoration(color: i == _index ? AppColors.blue : AppColors.border, borderRadius: BorderRadius.circular(10)))),
              )),
            IconButton(tooltip: 'Banner tiếp theo', onPressed: () => _go((_index + 1) % _count), icon: const Icon(Icons.chevron_right_rounded, color: AppColors.blue)),
            IconButton(tooltip: _paused ? 'Tiếp tục tự chuyển' : 'Tạm dừng tự chuyển', onPressed: () => setState(() { _paused = !_paused; _lastInteraction = DateTime.now(); }), icon: Icon(_paused ? Icons.play_arrow_rounded : Icons.pause_rounded, color: AppColors.muted)),
          ]),
        ]),
      ),
    );
  }
}
