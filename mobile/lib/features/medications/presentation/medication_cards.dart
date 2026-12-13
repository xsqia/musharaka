import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/status_chip.dart';
import '../data/medication_models.dart';

class MedicationDonationTile extends StatelessWidget {
  const MedicationDonationTile({super.key, required this.donation, this.trailing});

  final MedicationDonation donation;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final days = donation.daysToExpiry();
    return Card(
      child: ListTile(
        onTap: () => context.push('/medications/donations/${donation.id}'),
        leading: const CircleAvatar(
          backgroundColor: Color(0x1A2E7D32),
          child: Icon(Icons.medication_outlined, color: AppColors.primary),
        ),
        title: Text('${donation.medicationName} ${donation.dosage}'.trim(),
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(
          '${donation.form.label} • ${donation.quantityRemaining}/${donation.quantity} • '
          'ينتهي ${formatDate(donation.expiryDate)}${days <= 60 ? ' ($days يوم)' : ''}\n${donation.pharmacy.name}',
        ),
        isThreeLine: true,
        trailing: trailing ?? StatusChip(status: donation.status, label: donation.statusDisplay),
      ),
    );
  }
}

class MedicationRequestTile extends StatelessWidget {
  const MedicationRequestTile({super.key, required this.request});

  final MedicationRequest request;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        onTap: () => context.push('/medications/requests/${request.id}'),
        leading: const CircleAvatar(
          backgroundColor: Color(0x1A1565C0),
          child: Icon(Icons.healing_outlined, color: AppColors.info),
        ),
        title: Text(request.medicationName, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(
          '${request.requester.displayName} • ${request.quantityFulfilled}/${request.quantity} • '
          '${request.urgency.label}\n${request.pharmacy.name}',
        ),
        isThreeLine: true,
        trailing: StatusChip(status: request.status, label: request.statusDisplay),
      ),
    );
  }
}
