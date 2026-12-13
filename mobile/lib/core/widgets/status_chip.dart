import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Colour-coded label for workflow statuses coming from the API.
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status, required this.label});

  final String status;
  final String label;

  static Color colorFor(String status) => switch (status) {
        'available' || 'approved' || 'open' => AppColors.primary,
        'pending' || 'pending_review' || 'reserved' => AppColors.warning,
        'completed' || 'fulfilled' || 'distributed' => AppColors.info,
        'rejected' || 'cancelled' || 'expired' => AppColors.danger,
        _ => Colors.grey,
      };

  @override
  Widget build(BuildContext context) {
    final color = colorFor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12)),
    );
  }
}
