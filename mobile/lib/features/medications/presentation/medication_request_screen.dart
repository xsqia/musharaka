import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/utils/validators.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/image_field.dart';
import '../../auth/application/auth_controller.dart';
import '../../resources/data/resource_models.dart' show Urgency;
import '../application/medication_providers.dart';
import '../data/medication_repository.dart';
import 'pharmacy_picker.dart';

class MedicationRequestScreen extends ConsumerStatefulWidget {
  const MedicationRequestScreen({super.key});

  @override
  ConsumerState<MedicationRequestScreen> createState() => _MedicationRequestScreenState();
}

class _MedicationRequestScreenState extends ConsumerState<MedicationRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _dosage = TextEditingController();
  final _quantity = TextEditingController(text: '1');
  final _reason = TextEditingController();
  Urgency _urgency = Urgency.medium;
  int? _pharmacyId;
  XFile? _prescription;

  @override
  void dispose() {
    for (final c in [_name, _dosage, _quantity, _reason]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await ref.read(submitControllerProvider('med-request').notifier).run(() async {
      await ref.read(medicationRepositoryProvider).createRequest(
            pharmacyId: _pharmacyId!,
            medicationName: _name.text.trim(),
            dosage: _dosage.text.trim(),
            quantity: int.parse(_quantity.text.trim()),
            reason: _reason.text.trim(),
            urgency: _urgency,
            prescription: _prescription,
          );
    });
    if (!mounted) return;
    if (ok) {
      invalidateMedications(ref.invalidate);
      showMessage(context, 'تم إرسال طلبك للصيدلية، سنعلمك عند مراجعته.');
      context.pop();
    } else {
      showMessage(context, ref.read(submitControllerProvider('med-request')).error.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final submit = ref.watch(submitControllerProvider('med-request'));
    return Scaffold(
      appBar: AppBar(title: const Text('طلب دواء')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            PharmacyPicker(value: _pharmacyId, onChanged: (v) => setState(() => _pharmacyId = v)),
            const SizedBox(height: 12),
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'اسم الدواء'),
              validator: (v) => Validators.required(v, 'اسم الدواء'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: TextFormField(controller: _dosage, decoration: const InputDecoration(labelText: 'العيار'))),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _quantity,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'الكمية'),
                    validator: Validators.positiveInt,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<Urgency>(
              initialValue: _urgency,
              decoration: const InputDecoration(labelText: 'الأولوية'),
              items: [for (final u in Urgency.values) DropdownMenuItem(value: u, child: Text(u.label))],
              onChanged: (v) => setState(() => _urgency = v ?? _urgency),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _reason,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'سبب الحاجة / الحالة الصحية'),
              validator: (v) => Validators.required(v, 'السبب'),
            ),
            const SizedBox(height: 12),
            ImageField(value: _prescription, label: 'صورة الوصفة الطبية', onChanged: (f) => setState(() => _prescription = f)),
            const SizedBox(height: 24),
            LoadingButton(label: 'إرسال الطلب', icon: Icons.send, loading: submit.isLoading, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}
