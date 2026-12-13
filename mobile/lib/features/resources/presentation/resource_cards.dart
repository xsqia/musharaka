import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/status_chip.dart';
import '../data/resource_models.dart';

class DonationCard extends StatelessWidget {
  const DonationCard({super.key, required this.donation, this.showStatus = false});

  final ResourceDonation donation;
  final bool showStatus;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/resources/donations/${donation.id}'),
        child: Row(
          children: [
            AppImage(url: donation.image, width: 96, height: 96, icon: Icons.inventory_2_outlined),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(donation.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    const SizedBox(height: 4),
                    Text('${donation.categoryName} • ${donation.condition.label} • الكمية ${donation.quantity}',
                        style: TextStyle(color: Colors.grey.shade700, fontSize: 12)),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        if (donation.distanceKm != null) ...[
                          const Icon(Icons.place, size: 14, color: AppColors.primary),
                          Text(formatDistance(donation.distanceKm), style: const TextStyle(fontSize: 12)),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Text(timeAgo(donation.createdAt),
                              style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                        ),
                        if (showStatus) StatusChip(status: donation.status, label: donation.statusDisplay),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RequestCard extends StatelessWidget {
  const RequestCard({super.key, required this.request, this.showStatus = false});

  final ResourceRequest request;
  final bool showStatus;

  @override
  Widget build(BuildContext context) {
    final urgent = request.urgency == Urgency.high;
    return Card(
      child: ListTile(
        onTap: () => context.push('/resources/requests/${request.id}'),
        leading: CircleAvatar(
          backgroundColor: (urgent ? AppColors.danger : AppColors.info).withValues(alpha: 0.12),
          child: Icon(Icons.front_hand_outlined, color: urgent ? AppColors.danger : AppColors.info),
        ),
        title: Text(request.title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(
          '${request.categoryName} • ${request.urgency.label}'
          '${request.distanceKm != null ? ' • ${formatDistance(request.distanceKm)}' : ''}',
        ),
        trailing: showStatus ? StatusChip(status: request.status, label: request.statusDisplay) : null,
      ),
    );
  }
}
