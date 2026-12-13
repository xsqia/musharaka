import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/location/location_service.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/map_widgets.dart';
import '../../auth/application/auth_controller.dart';
import '../application/resource_providers.dart';
import '../data/resource_models.dart';
import '../data/resource_repository.dart';

class RequestFormScreen extends ConsumerStatefulWidget {
  const RequestFormScreen({super.key});

  @override
  ConsumerState<RequestFormScreen> createState() => _RequestFormScreenState();
}

class _RequestFormScreenState extends ConsumerState<RequestFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _quantity = TextEditingController(text: '1');
  final _address = TextEditingController();
  int? _categoryId;
  Urgency _urgency = Urgency.medium;
  double _radius = 5;
  LatLng? _location;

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
    ResourceRequest? created;
    final ok = await ref.read(submitControllerProvider('resource-request').notifier).run(() async {
      created = await ref.read(resourceRepositoryProvider).createRequest(
            categoryId: _categoryId!,
            title: _title.text.trim(),
            description: _description.text.trim(),
            quantity: int.parse(_quantity.text.trim()),
            urgency: _urgency,
            location: location,
            radiusKm: _radius.round(),
            address: _address.text.trim(),
          );
    });
    if (!mounted) return;
    if (ok) {
      invalidateResources(ref.invalidate);
      showMessage(context, 'تم نشر طلبك، سنعلمك عند توفر تبرع مناسب قريب منك.');
      context.pushReplacement('/resources/requests/${created!.id}');
    } else {
      showMessage(context, ref.read(submitControllerProvider('resource-request')).error.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider).valueOrNull ?? const [];
    final submit = ref.watch(submitControllerProvider('resource-request'));
    return Scaffold(
      appBar: AppBar(title: const Text('اطلب مساعدة')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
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
              decoration: const InputDecoration(labelText: 'ماذا تحتاج؟'),
              validator: (v) => Validators.required(v, 'العنوان'),
            ),
            const SizedBox(height: 12),
            TextFormField(controller: _description, maxLines: 3, decoration: const InputDecoration(labelText: 'التفاصيل')),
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
                  child: DropdownButtonFormField<Urgency>(
                    initialValue: _urgency,
                    decoration: const InputDecoration(labelText: 'الأولوية'),
                    items: [for (final u in Urgency.values) DropdownMenuItem(value: u, child: Text(u.label))],
                    onChanged: (v) => setState(() => _urgency = v ?? _urgency),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text('نطاق البحث: ${_radius.round()} كم'),
            Slider(value: _radius, min: 1, max: 50, divisions: 49, onChanged: (v) => setState(() => _radius = v)),
            LocationField(
              value: _location,
              label: 'موقعك (يُستخدم موقعك الحالي إن تركته)',
              onChanged: (p) => setState(() => _location = p),
            ),
            const SizedBox(height: 12),
            TextFormField(controller: _address, decoration: const InputDecoration(labelText: 'وصف العنوان')),
            const SizedBox(height: 24),
            LoadingButton(label: 'نشر الطلب', icon: Icons.send, loading: submit.isLoading, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}
