import 'package:flutter/material.dart';

/// Lencana role: Mahasiswa / Pemilik / Admin, dengan warna berbeda.
class RoleBadge extends StatelessWidget {
  final String role;
  final bool compact;
  const RoleBadge({super.key, required this.role, this.compact = false});

  static String label(String role) => switch (role) {
        'owner' => 'Pemilik',
        'admin' => 'Admin',
        _ => 'Mahasiswa',
      };

  @override
  Widget build(BuildContext context) {
    final (IconData icon, MaterialColor color) = switch (role) {
      'owner' => (Icons.storefront_outlined, Colors.orange),
      'admin' => (Icons.admin_panel_settings_outlined, Colors.deepPurple),
      _ => (Icons.school_outlined, Colors.teal),
    };
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12, vertical: compact ? 3 : 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 14 : 18, color: color.shade800),
          SizedBox(width: compact ? 4 : 6),
          Text(
            label(role),
            style: TextStyle(
              color: color.shade800,
              fontWeight: FontWeight.w600,
              fontSize: compact ? 12 : 14,
            ),
          ),
        ],
      ),
    );
  }
}
