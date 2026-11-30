
import 'package:flutter/material.dart';

import '../features/auth/data/auth_api.dart';

import '../features/candidate/screens/candidate_home_screen.dart';
import '../features/recruiter/screens/recruiter_home_screen.dart';
import '../features/admin/screens/admin_home_screen.dart';

class RoleHomeRouter extends StatelessWidget {
  final AuthSession session;
  final VoidCallback onLogout;

  const RoleHomeRouter({
    super.key,
    required this.session,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    switch (session.role) {
      case 'candidate':
        return CandidateHomeScreen(
          session: session,
          onLogout: onLogout,
        );

      case 'recruiter':
        return RecruiterHomeScreen(
          session: session,
          onLogout: onLogout,
        );

      case 'admin':
        return AdminHomeScreen(
          session: session,
          onLogout: onLogout,
        );

      default:
        return Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Tài khoản có vai trò không hợp lệ.',
                ),
                const SizedBox(height: 15),
                OutlinedButton(
                  onPressed: onLogout,
                  child: const Text('Đăng xuất'),
                ),
              ],
            ),
          ),
        );
    }
  }
}
