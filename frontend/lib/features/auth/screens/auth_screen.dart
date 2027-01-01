import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_widgets.dart';
import '../data/auth_api.dart';

// ==================== BẢNG MÀU ====================

const _navy = Color(0xFF243B53);
const _blue = Color(0xFF426B9C);
const _iconColor = Color(0xFF3678D4);
const _muted = Color(0xFF64788F);
const _background = Color(0xFFF4F8FD);
const _lightBlue = Color(0xFFE5EDF7);
const _line = Color(0xFFD6E0EC);

const _lavender = Color(0xFFEFEDF8);
const _lavenderBorder = Color(0xFFD8D2EB);
const _lavenderIcon = Color(0xFF8070BA);
const _lavenderText = Color(0xFF62577E);

// ==================== AUTH SCREEN ====================

class AuthScreen extends StatefulWidget {
  final bool startWithRegister;
  final VoidCallback onBack;
  final Future<void> Function(AuthSession) onSuccess;

  const AuthScreen({
    super.key,
    required this.startWithRegister,
    required this.onBack,
    required this.onSuccess,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();

  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  final _api = AuthApi();

  late bool _register;

  bool _hidden = true;
  bool _busy = false;

  String _role = 'candidate';

  @override
  void initState() {
    super.initState();
    _register = widget.startWithRegister;
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  // ==================== CHUYỂN CHẾ ĐỘ ====================

  void _changeMode(bool register) {
    if (_busy) return;

    setState(() {
      _register = register;
      _hidden = true;
    });

    _formKey.currentState?.reset();
  }

  // ==================== ĐĂNG NHẬP / ĐĂNG KÝ ====================

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _busy = true);

    try {
      if (_register) {
        await _api.register(
          fullName: _name.text,
          email: _email.text,
          password: _password.text,
          role: _role,
        );

        if (!mounted) return;

        setState(() {
          _register = false;
          _password.clear();
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đăng ký thành công! Hãy đăng nhập.'),
            backgroundColor: Color(0xFF248970),
          ),
        );
      } else {
        final session = await _api.login(
          email: _email.text,
          password: _password.text,
        );

        await widget.onSuccess(session);
      }
    } catch (error) {
      if (!mounted) return;

      final message = error is ApiException
          ? error.message
          : 'Có lỗi xảy ra. Vui lòng thử lại.';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: const Color(0xFFB84D5C),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  // ==================== STYLE Ô NHẬP LIỆU ====================

  OutlineInputBorder _inputBorder(Color color) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(9),
      borderSide: BorderSide(color: color),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: Colors.white,

      prefixIcon: Icon(icon, color: _iconColor, size: 22),

      suffixIcon: suffixIcon,

      labelStyle: const TextStyle(
        color: _muted,
        fontSize: 15,
        fontWeight: FontWeight.w500,
      ),

      floatingLabelStyle: const TextStyle(
        color: _blue,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),

      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),

      border: _inputBorder(_line),
      enabledBorder: _inputBorder(_line),

      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: const BorderSide(color: _iconColor, width: 1.5),
      ),

      errorBorder: _inputBorder(const Color(0xFFB84D5C)),

      focusedErrorBorder: _inputBorder(const Color(0xFFB84D5C)),

      errorStyle: const TextStyle(color: Color(0xFFB84D5C), fontSize: 13),
    );
  }

  static const _inputStyle = TextStyle(color: _navy, fontSize: 16, height: 1.5);

  // ==================== TAB ĐĂNG NHẬP / ĐĂNG KÝ ====================

  Widget _modeSelector() {
    return SegmentedButton<bool>(
      segments: const [
        ButtonSegment<bool>(value: false, label: Text('Đăng nhập')),
        ButtonSegment<bool>(value: true, label: Text('Đăng ký')),
      ],

      selected: {_register},

      onSelectionChanged: _busy
          ? null
          : (value) {
              _changeMode(value.first);
            },

      showSelectedIcon: false,

      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith<Color>((states) {
          if (states.contains(WidgetState.selected)) {
            return _lightBlue;
          }

          return Colors.white;
        }),

        foregroundColor: WidgetStateProperty.resolveWith<Color>((states) {
          if (states.contains(WidgetState.selected)) {
            return _blue;
          }

          return _muted;
        }),

        side: const WidgetStatePropertyAll(BorderSide(color: _line)),

        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        ),

        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        ),

        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  // ==================== CHỌN VAI TRÒ ====================

  Widget _roleOption({
    required String value,
    required String label,
    required IconData icon,
  }) {
    final selected = _role == value;

    return ChoiceChip(
      label: Text(label),

      avatar: Icon(
        icon,
        size: 19,
        color: selected ? _lavenderIcon : _iconColor,
      ),

      selected: selected,

      onSelected: _busy
          ? null
          : (_) {
              setState(() => _role = value);
            },

      showCheckmark: false,

      backgroundColor: Colors.white,
      selectedColor: _lavender,

      color: WidgetStateProperty.resolveWith<Color>((states) {
        if (states.contains(WidgetState.selected)) {
          return _lavender;
        }

        return Colors.white;
      }),

      surfaceTintColor: Colors.transparent,
      elevation: 0,
      pressElevation: 0,

      side: BorderSide(color: selected ? _lavenderBorder : _line),

      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),

      labelStyle: TextStyle(
        color: selected ? _lavenderText : _navy,
        fontSize: 15,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
      ),

      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
    );
  }

  // ==================== NÚT XÁC NHẬN ====================

  ButtonStyle _submitButtonStyle() {
    return FilledButton.styleFrom(
      backgroundColor: _blue,
      foregroundColor: Colors.white,
      disabledBackgroundColor: _lightBlue,
      disabledForegroundColor: _muted,
      elevation: 0,

      minimumSize: const Size(0, 48),

      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),

      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),

      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
    );
  }

  // ==================== BỐ CỤC CHÍNH ====================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,

      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 980;

          return Row(
            children: [
              if (wide) const Expanded(flex: 11, child: _AuthVisualPanel()),

              Expanded(
                flex: 10,
                child: SafeArea(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: wide ? 42 : 20,
                      vertical: 24,
                    ),

                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 470),

                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (!wide) const _MobileAuthBanner(),

                            if (!wide) const SizedBox(height: 22),

                            _formContent(),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ==================== FORM ĐĂNG NHẬP / ĐĂNG KÝ ====================

  Widget _formContent() {
    return Entrance(
      child: Container(
        padding: const EdgeInsets.all(24),

        decoration: BoxDecoration(
          color: Colors.white,

          borderRadius: BorderRadius.circular(28),

          border: Border.all(color: AppColors.border),

          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 18,
              offset: const Offset(0, 10),
            ),
          ],
        ),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // LOGO VÀ NÚT ĐÓNG
            Row(
              children: [
                const _SalioLogo(),

                const Spacer(),

                IconButton(
                  tooltip: 'Quay lại',
                  onPressed: widget.onBack,

                  icon: const Icon(
                    Icons.close_rounded,
                    color: _muted,
                    size: 24,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 28),

            // TIÊU ĐỀ
            Text(
              _register ? 'Tạo tài khoản Salio' : 'Chào mừng trở lại!',

              style: const TextStyle(
                color: _navy,
                fontSize: 28,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                height: 1.3,
              ),
            ),

            const SizedBox(height: 10),

            Text(
              _register
                  ? 'Đăng ký để bắt đầu hành trình tìm việc '
                        'hoặc tuyển dụng cùng Salio.'
                  : 'Đăng nhập để tiếp tục trải nghiệm nền tảng '
                        'tuyển dụng hiện đại của Salio.',

              style: const TextStyle(color: _muted, fontSize: 15, height: 1.6),
            ),

            const SizedBox(height: 22),

            _modeSelector(),

            const SizedBox(height: 24),

            // FORM
            Form(
              key: _formKey,

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // HỌ VÀ TÊN
                  if (_register) ...[
                    TextFormField(
                      controller: _name,

                      cursorColor: _iconColor,

                      style: _inputStyle,

                      decoration: _inputDecoration(
                        label: 'Họ và tên',
                        icon: Icons.person_outline_rounded,
                      ),

                      validator: (value) {
                        if ((value ?? '').trim().length < 2) {
                          return 'Vui lòng nhập họ tên.';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 16),
                  ],

                  // EMAIL
                  TextFormField(
                    controller: _email,

                    keyboardType: TextInputType.emailAddress,

                    cursorColor: _iconColor,

                    style: _inputStyle,

                    decoration: _inputDecoration(
                      label: 'Email',
                      icon: Icons.email_outlined,
                    ),

                    validator: (value) {
                      final text = (value ?? '').trim();

                      if (!RegExp(
                        r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                      ).hasMatch(text)) {
                        return 'Email không hợp lệ.';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 16),

                  // MẬT KHẨU
                  TextFormField(
                    controller: _password,

                    obscureText: _hidden,

                    cursorColor: _iconColor,

                    style: _inputStyle,

                    decoration: _inputDecoration(
                      label: 'Mật khẩu',
                      icon: Icons.lock_outline_rounded,

                      suffixIcon: IconButton(
                        tooltip: _hidden ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',

                        onPressed: () {
                          setState(() => _hidden = !_hidden);
                        },

                        icon: Icon(
                          _hidden
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,

                          color: _muted,
                          size: 21,
                        ),
                      ),
                    ),

                    validator: (value) {
                      if ((value ?? '').isEmpty) {
                        return 'Vui lòng nhập mật khẩu.';
                      }

                      if (_register && (value ?? '').length < 8) {
                        return 'Mật khẩu cần ít nhất 8 ký tự.';
                      }

                      return null;
                    },
                  ),

                  // VAI TRÒ
                  if (_register) ...[
                    const SizedBox(height: 18),

                    const Text(
                      'Bạn tham gia với vai trò:',

                      style: TextStyle(
                        color: _navy,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    const SizedBox(height: 10),

                    Wrap(
                      spacing: 10,
                      runSpacing: 8,

                      children: [
                        _roleOption(
                          value: 'candidate',
                          label: 'Ứng viên',
                          icon: Icons.person_outline_rounded,
                        ),

                        _roleOption(
                          value: 'recruiter',
                          label: 'Nhà tuyển dụng',
                          icon: Icons.business_center_outlined,
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 24),

                  // NÚT ĐĂNG NHẬP / ĐĂNG KÝ
                  SizedBox(
                    width: double.infinity,

                    child: FilledButton.icon(
                      onPressed: _busy ? null : _submit,

                      style: _submitButtonStyle(),

                      icon: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,

                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: _blue,
                              ),
                            )
                          : const Icon(Icons.arrow_forward_rounded, size: 21),

                      label: Text(_register ? 'Tạo tài khoản' : 'Đăng nhập'),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // CHUYỂN CHẾ ĐỘ
                  Center(
                    child: TextButton(
                      onPressed: _busy ? null : () => _changeMode(!_register),

                      style: TextButton.styleFrom(
                        foregroundColor: _blue,

                        textStyle: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      child: Text(
                        _register
                            ? 'Đã có tài khoản? Đăng nhập'
                            : 'Chưa có tài khoản? Đăng ký',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== LOGO SALIO ====================

class _SalioLogo extends StatelessWidget {
  final bool light;

  const _SalioLogo({this.light = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(light ? 10 : 0),
          child: Image.asset(
            'assets/images/salio_logo.png',
            width: 42,
            height: 42,
            fit: BoxFit.contain,
          ),
        ),

        const SizedBox(width: 10),

        Text(
          'Salio',

          style: TextStyle(
            color: light ? Colors.white : _navy,
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.7,
          ),
        ),
      ],
    );
  }
}

// ==================== KHUNG HÌNH ẢNH DESKTOP ====================

class _AuthVisualPanel extends StatelessWidget {
  const _AuthVisualPanel();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(22),

      child: ClipRRect(
        borderRadius: BorderRadius.circular(34),

        child: Stack(
          fit: StackFit.expand,

          children: [
            Image.asset(
              'assets/images/auth_side.jpg',

              fit: BoxFit.cover,

              errorBuilder: (context, error, stackTrace) {
                return Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,

                      colors: [Color(0xFF243B53), Color(0xFF426B9C)],
                    ),
                  ),

                  child: const Center(
                    child: Icon(
                      Icons.image_outlined,
                      size: 90,
                      color: Colors.white,
                    ),
                  ),
                );
              },
            ),

            // LỚP PHỦ GIÚP CHỮ DỄ ĐỌC
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,

                  colors: [_navy.withOpacity(0.05), _navy.withOpacity(0.75)],
                ),
              ),
            ),

            // NỘI DUNG BÊN TRÁI
            const Positioned(
              left: 28,
              right: 28,
              bottom: 30,

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  _SalioLogo(light: true),

                  SizedBox(height: 22),

                  Text(
                    'Kết nối cơ hội.\nMở lối tương lai.',

                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      height: 1.25,
                    ),
                  ),

                  SizedBox(height: 12),

                  Text(
                    'Salio mang đến trải nghiệm tuyển dụng rõ ràng, '
                    'hiện đại và trực quan cho cả ứng viên '
                    'và nhà tuyển dụng.',

                    style: TextStyle(
                      color: Color(0xFFE9F1FF),
                      fontSize: 15,
                      height: 1.7,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== BANNER MOBILE ====================

class _MobileAuthBanner extends StatelessWidget {
  const _MobileAuthBanner();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),

      child: SizedBox(
        height: 190,
        width: double.infinity,

        child: Stack(
          fit: StackFit.expand,

          children: [
            Image.asset(
              'assets/images/auth_side.jpg',

              fit: BoxFit.cover,

              errorBuilder: (context, error, stackTrace) {
                return Container(
                  color: _lightBlue,

                  child: const Center(
                    child: Icon(
                      Icons.image_outlined,
                      size: 60,
                      color: _iconColor,
                    ),
                  ),
                );
              },
            ),

            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,

                  colors: [_navy.withOpacity(0.05), _navy.withOpacity(0.70)],
                ),
              ),
            ),

            const Positioned(
              left: 18,
              right: 18,
              bottom: 18,

              child: Text(
                'Salio - nền tảng tuyển dụng hiện đại '
                'cho hành trình nghề nghiệp của bạn.',

                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
