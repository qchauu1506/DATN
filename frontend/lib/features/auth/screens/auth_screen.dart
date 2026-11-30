import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_widgets.dart';
import '../data/auth_api.dart';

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

  void _changeMode(bool register) {
    if (_busy) return;

    setState(() {
      _register = register;
      _hidden = true;
    });

    _formKey.currentState?.reset();
  }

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FD),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 980;

          return Row(
            children: [
              if (wide)
                const Expanded(
                  flex: 11,
                  child: _AuthVisualPanel(),
                ),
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
                        constraints: const BoxConstraints(
                          maxWidth: 470,
                        ),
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
            Row(
              children: [
                const CareerLogo(),
                const Spacer(),
                IconButton(
                  onPressed: widget.onBack,
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 28),
            Text(
              _register ? 'Tạo tài khoản Salio' : 'Chào mừng trở lại!',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 10),
            Text(
              _register
                  ? 'Đăng ký để bắt đầu hành trình tìm việc hoặc tuyển dụng cùng Salio.'
                  : 'Đăng nhập để tiếp tục trải nghiệm nền tảng tuyển dụng hiện đại của Salio.',
              style: const TextStyle(
                color: AppColors.muted,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 22),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: false,
                  label: Text('Đăng nhập'),
                ),
                ButtonSegment(
                  value: true,
                  label: Text('Đăng ký'),
                ),
              ],
              selected: {_register},
              onSelectionChanged: (value) {
                _changeMode(value.first);
              },
            ),
            const SizedBox(height: 24),
            Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_register) ...[
                    TextFormField(
                      controller: _name,
                      decoration: const InputDecoration(
                        labelText: 'Họ và tên',
                        prefixIcon: Icon(Icons.person_outline_rounded),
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
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                    validator: (value) {
                      final text = (value ?? '').trim();
                      if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                          .hasMatch(text)) {
                        return 'Email không hợp lệ.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _password,
                    obscureText: _hidden,
                    decoration: InputDecoration(
                      labelText: 'Mật khẩu',
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      suffixIcon: IconButton(
                        onPressed: () {
                          setState(() => _hidden = !_hidden);
                        },
                        icon: Icon(
                          _hidden
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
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
                  if (_register) ...[
                    const SizedBox(height: 18),
                    const Text(
                      'Bạn tham gia với vai trò:',
                      style: TextStyle(
                        color: AppColors.navy,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      children: [
                        ChoiceChip(
                          label: const Text('Ứng viên'),
                          selected: _role == 'candidate',
                          onSelected: (_) {
                            setState(() => _role = 'candidate');
                          },
                        ),
                        ChoiceChip(
                          label: const Text('Nhà tuyển dụng'),
                          selected: _role == 'recruiter',
                          onSelected: (_) {
                            setState(() => _role = 'recruiter');
                          },
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _busy ? null : _submit,
                      icon: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.arrow_forward_rounded),
                      label: Text(
                        _register ? 'Tạo tài khoản' : 'Đăng nhập',
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: TextButton(
                      onPressed: _busy ? null : () => _changeMode(!_register),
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
                      colors: [
                        Color(0xFF173758),
                        Color(0xFF3B79DA),
                      ],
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
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withOpacity(0.08),
                    Colors.black.withOpacity(0.60),
                  ],
                ),
              ),
            ),
            const Positioned(
              left: 28,
              right: 28,
              bottom: 30,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CareerLogo(light: true),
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
                    'hiện đại và trực quan cho cả ứng viên và nhà tuyển dụng.',
                    style: TextStyle(
                      color: Color(0xFFE9F1FF),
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
                  color: const Color(0xFFDDEBFF),
                  child: const Center(
                    child: Icon(
                      Icons.image_outlined,
                      size: 60,
                      color: AppColors.blue,
                    ),
                  ),
                );
              },
            ),
            Container(
              color: Colors.black.withOpacity(0.28),
            ),
            const Positioned(
              left: 18,
              right: 18,
              bottom: 18,
              child: Text(
                'Salio - nền tảng tuyển dụng hiện đại cho hành trình nghề nghiệp của bạn.',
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