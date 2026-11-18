import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import 'login_screen.dart';

class HomeScreen extends StatelessWidget {
  final AppUser user;
  const HomeScreen({super.key, required this.user});

  Future<void> _logout(BuildContext context) async {
    await AuthService().logout();
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final roleLabel = switch (user.role) {
      'student' => 'Mahasiswa',
      'owner' => 'Pemilik tempat',
      'admin' => 'Admin',
      _ => user.role,
    };
    return Scaffold(
      appBar: AppBar(
        title: const Text('NugasSpot'),
        actions: [
          IconButton(
            tooltip: 'Keluar',
            icon: const Icon(Icons.logout),
            onPressed: () => _logout(context),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Halo, ${user.name}',
                style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('${user.email} · $roleLabel', style: t.bodyMedium),
            const SizedBox(height: 32),
            Text('Belum ada tempat untuk ditampilkan.', style: t.bodyLarge),
          ],
        ),
      ),
    );
  }
}
