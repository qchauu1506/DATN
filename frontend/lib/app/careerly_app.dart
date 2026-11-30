
import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/storage/session_store.dart';

import '../features/auth/data/auth_api.dart';
import '../features/auth/screens/welcome_screen.dart';
import '../features/auth/screens/auth_screen.dart';

import 'role_home_router.dart';

class CareerlyApp extends StatefulWidget {
  const CareerlyApp({super.key});

  @override
  State<CareerlyApp> createState() => _CareerlyAppState();
}

class _CareerlyAppState extends State<CareerlyApp> {
  final AuthApi _authApi = AuthApi();

  bool _loading = true;
  bool _showAuth = false;
  bool _register = false;

  AuthSession? _session;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  // ======================================
  // KIỂM TRA PHIÊN ĐĂNG NHẬP ĐÃ LƯU
  // ======================================

  Future<void> _restoreSession() async {
    AuthSession? restored;

    try {
      final saved = await SessionStore.instance.load();

      if (saved != null) {
        final valid = await _authApi.validateToken(
          saved.accessToken,
        );

        if (valid) {
          restored = saved;
        } else {
          await SessionStore.instance.clear();
        }
      }
    } catch (_) {
      // Nếu Backend mất kết nối, không tự
      // cấp quyền truy cập bằng token chưa
      // được xác minh.
    }

    if (!mounted) return;

    setState(() {
      _session = restored;
      _loading = false;
    });
  }

  // ======================================
  // ĐĂNG NHẬP / ĐĂNG KÝ
  // ======================================

  void _openAuth(bool register) {
    setState(() {
      _register = register;
      _showAuth = true;
    });
  }

  // ======================================
  // SAU KHI ĐĂNG NHẬP THÀNH CÔNG
  // ======================================

  Future<void> _onLoginSuccess(
    AuthSession session,
  ) async {
    await SessionStore.instance.save(session);

    if (!mounted) return;

    setState(() {
      _session = session;
      _showAuth = false;
    });
  }

  // ======================================
  // ĐĂNG XUẤT
  // ======================================

  Future<void> _logout() async {
    await SessionStore.instance.clear();

    if (!mounted) return;

    setState(() {
      _session = null;
      _showAuth = false;
    });
  }

  // ======================================
  // LẤY MÀN HÌNH HIỆN TẠI
  // ======================================

  Widget _currentPage() {
    if (_loading) {
      return const Scaffold(
        key: ValueKey('loading'),
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_session != null) {
      return RoleHomeRouter(
        key: ValueKey('role_${_session!.role}'),
        session: _session!,
        onLogout: () {
          _logout();
        },
      );
    }

    if (_showAuth) {
      return AuthScreen(
        key: const ValueKey('auth'),
        startWithRegister: _register,
        onBack: () {
          setState(() => _showAuth = false);
        },
        onSuccess: _onLoginSuccess,
      );
    }

    return WelcomeScreen(
      key: const ValueKey('welcome'),
      onLogin: () => _openAuth(false),
      onRegister: () => _openAuth(true),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Salio',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: AnimatedSwitcher(
        duration: const Duration(
          milliseconds: 350,
        ),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          final position = Tween<Offset>(
            begin: const Offset(0.025, 0.02),
            end: Offset.zero,
          ).animate(animation);

          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: position,
              child: child,
            ),
          );
        },
        child: _currentPage(),
      ),
    );
  }
}
