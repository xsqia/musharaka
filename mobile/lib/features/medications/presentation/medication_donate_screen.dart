import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/image_field.dart';
import '../../auth/application/auth_controller.dart';
import '../application/medication_providers.dart';
import '../data/medication_models.dart';
import '../data/medication_repository.dart';
import 'pharmacy_picker.dart';

/// Minimum shelf life accepted by the platform (mirrors the backend rule).
const minExpiryDays = 30;

DateTime earliestAcceptedExpiry([DateTime? now]) {
  final today = now ?? DateTime.now();
  return DateTime(today.year, today.month, today.day).add(const Duration(days: minExpiryDays));
}

class MedicationDonateScreen extends ConsumerStatefulWidget {
  const MedicationDonateScreen({super.key});

  @override
  ConsumerState<MedicationDonateScreen> createState() => _MedicationDonateScreenState();
}

class _MedicationDonateScreenState extends ConsumerState<MedicationDonateScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _dosage = TextEditingController();
  final _quantity = TextEditingController(text: '1');
  final _storage = TextEditingController();
  final _notes = TextEditingController();
  DosageForm _form = DosageForm.tablet;
  DateTime? _expiry;
  int? _pharmacyId;
  XFile? _image;
  bool _expiryError = false;

  @override
  void dispose() {
    for (final c in [_name, _dosage, _quantity, _storage, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickExpiry() async {
    final earliest = earliestAcceptedExpiry();
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiry ?? earliest,
      firstDate: earliest,
      lastDate: DateTime.now().add(const Duration(days: 365 * 10)),
      helpText: 'تاريخ انتهاء الصلاحية',
    );
    if (picked != null) {
      setState(() {
        _expiry = picked;
        _expiryError = false;
      });
    }
  }

  Future<void> _submit() async {
    final valid = _formKey.currentState!.validate();
    setState(() => _expiryError = _expiry == null);
    if (!valid || _expiry == null) return;
    final ok = await ref.read(submitControllerProvider('med-donation').notifier).run(() async {
      await ref.read(medicationRepositoryProvider).createDonation(
            pharmacyId: _pharmacyId!,
            medicationName: _name.text.trim(),
            dosage: _dosage.text.trim(),
            form: _form,
            quantity: int.parse(_quantity.text.trim()),
            expiryDate: _expiry!,
            storageCondition: _storage.text.trim(),
            notes: _notes.text.trim(),
            image: _image,
          );
    });
    if (!mounted) return;
    if (ok) {
      invalidateMedications(ref.invalidate);
      showMessage(context, 'تم إرسال الدواء للصيدلية، سلّمه لها ليتم فحصه واعتماده.');
      context.pop();
    } else {
      showMessage(context, ref.read(submitControllerProvider('med-donation')).error.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final submit = ref.watch(submitControllerProvider('med-donation'));
    return Scaffold(
      appBar: AppBar(title: const Text('تبرع بدواء')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.amber.shade50, borderRadius: BorderRadius.circular(10)),
              child: const Text(
                'حفاظاً على السلامة: يُسلَّم الدواء لصيدلية معتمدة تفحصه قبل توزيعه، '
                'ويجب أن تكون صلاحيته $minExpiryDays يوماً على الأقل.',
              ),
            ),
            const SizedBox(height: 16),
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
                Expanded(
                  child: TextFormField(
                    controller: _dosage,
                    decoration: const InputDecoration(labelText: 'العيار', hintText: '500mg'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<DosageForm>(
                    initialValue: _form,
                    decoration: const InputDecoration(labelText: 'الشكل'),
                    items: [for (final f in DosageForm.values) DropdownMenuItem(value: f, child: Text(f.label))],
                    onChanged: (v) => setState(() => _form = v ?? _form),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _quantity,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'الكمية (عبوات)'),
              validator: Validators.positiveInt,
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: _pickExpiry,
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'تاريخ انتهاء الصلاحية',
                  prefixIcon: const Icon(Icons.event),
                  errorText: _expiryError ? 'تاريخ الانتهاء مطلوب' : null,
                ),
                child: Text(_expiry == null ? 'اختر التاريخ' : formatDate(_expiry)),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(controller: _storage, decoration: const InputDecoration(labelText: 'شروط التخزين (اختياري)')),
            const SizedBox(height: 12),
            TextFormField(controller: _notes, maxLines: 2, decoration: const InputDecoration(labelText: 'ملاحظات')),
            const SizedBox(height: 12),
            ImageField(value: _image, label: 'صورة العبوة', onChanged: (f) => setState(() => _image = f)),
            const SizedBox(height: 24),
            LoadingButton(label: 'إرسال للصيدلية', icon: Icons.send, loading: submit.isLoading, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}
