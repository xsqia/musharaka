import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/location/location_service.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/image_field.dart';
import '../../../core/widgets/map_widgets.dart';
import '../../auth/application/auth_controller.dart';
import '../application/resource_providers.dart';
import '../data/resource_models.dart';
import '../data/resource_repository.dart';

class DonationFormScreen extends ConsumerStatefulWidget {
  const DonationFormScreen({super.key});

  @override
  ConsumerState<DonationFormScreen> createState() => _DonationFormScreenState();
}

class _DonationFormScreenState extends ConsumerState<DonationFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _quantity = TextEditingController(text: '1');
  final _address = TextEditingController();
  int? _categoryId;
  ItemCondition _condition = ItemCondition.good;
  LatLng? _location;
  XFile? _image;

  @override
  void initState() {
    super.initState();
    final user = ref.read(currentUserProvider);
    _location = user?.location;
    _address.text = user?.address ?? '';
  }

  @override
  void dispose() {
    for (final c in [_title, _description, _quantity, _address]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final LatLng location = _location ?? await ref.read(currentLocationProvider.future);
    final ok = await ref.read(submitControllerProvider('resource-donation').notifier).run(() async {
      await ref.read(resourceRepositoryProvider).createDonation(
            categoryId: _categoryId!,
            title: _title.text.trim(),
            description: _description.text.trim(),
            quantity: int.parse(_quantity.text.trim()),
            condition: _condition,
            location: location,
            address: _address.text.trim(),
            image: _image,
          );
    });
    if (!mounted) return;
    if (ok) {
      invalidateResources(ref.invalidate);
      final category = ref.read(categoriesProvider).valueOrNull?.where((c) => c.id == _categoryId).firstOrNull;
      showMessage(
        context,
        category?.requiresReview ?? false
            ? 'تم إرسال التبرع، سيظهر بعد مراجعة الإدارة.'
            : 'شكراً لك! تبرعك متاح الآن للمحتاجين القريبين.',
      );
      context.pop();
    } else {
      showMessage(context, ref.read(submitControllerProvider('resource-donation')).error.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider).valueOrNull ?? const [];
    final submit = ref.watch(submitControllerProvider('resource-donation'));
    return Scaffold(
      appBar: AppBar(title: const Text('تبرع بمورد')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'للتبرع بالأدوية استخدم "تبرع بدواء" حتى تراجعه صيدلية معتمدة.',
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              initialValue: _categoryId,
              decoration: const InputDecoration(labelText: 'التصنيف'),
              items: [for (final c in categories) DropdownMenuItem(value: c.id, child: Text(c.name))],
              onChanged: (v) => setState(() => _categoryId = v),
              validator: (v) => v == null ? 'اختر التصنيف' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'ماذا تريد أن تتبرع؟', hintText: 'مثال: كرسي متحرك'),
              validator: (v) => Validators.required(v, 'العنوان'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _description,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'الوصف'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _quantity,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'الكمية'),
                    validator: Validators.positiveInt,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<ItemCondition>(
                    initialValue: _condition,
                    decoration: const InputDecoration(labelText: 'الحالة'),
                    items: [
                      for (final c in ItemCondition.values) DropdownMenuItem(value: c, child: Text(c.label)),
                    ],
                    onChanged: (v) => setState(() => _condition = v ?? _condition),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LocationField(
              value: _location,
              label: 'موقع الاستلام (يُستخدم موقعك الحالي إن تركته)',
              onChanged: (p) => setState(() => _location = p),
            ),
            const SizedBox(height: 12),
            TextFormField(controller: _address, decoration: const InputDecoration(labelText: 'وصف العنوان')),
            const SizedBox(height: 12),
            ImageField(value: _image, onChanged: (f) => setState(() => _image = f)),
            const SizedBox(height: 24),
            LoadingButton(label: 'نشر التبرع', icon: Icons.volunteer_activism, loading: submit.isLoading, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}
