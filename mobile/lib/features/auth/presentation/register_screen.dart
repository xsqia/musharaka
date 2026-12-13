import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/image_field.dart';
import '../../../core/widgets/map_widgets.dart';
import '../application/auth_controller.dart';
import '../data/app_user.dart';
import '../data/auth_repository.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _orgName = TextEditingController();
  final _license = TextEditingController();
  final _hours = TextEditingController();
  UserRole _role = UserRole.individual;
  LatLng? _location;
  XFile? _licenseFile;
  Map<String, String> _serverErrors = const {};

  bool get _isOrg => _role != UserRole.individual;

  @override
  void dispose() {
    for (final c in [_email, _password, _firstName, _lastName, _phone, _address, _orgName, _license, _hours]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _serverErrors = const {});
    if (!_formKey.currentState!.validate()) return;
    if (_isOrg && _location == null) {
      setState(() => _serverErrors = {'location': 'الموقع مطلوب للصيدليات والجمعيات.'});
      return;
    }
    final data = RegistrationData(
      email: _email.text,
      password: _password.text,
      firstName: _firstName.text,
      lastName: _lastName.text,
      role: _role,
      phone: _phone.text,
      address: _address.text,
      location: _location,
      organizationName: _orgName.text,
      licenseNumber: _license.text,
      workingHours: _hours.text,
      licenseFile: _licenseFile,
    );
    final ok = await ref
        .read(submitControllerProvider('register').notifier)
        .run(() => ref.read(authControllerProvider.notifier).register(data));
    if (!mounted) return;
    final error = ref.read(submitControllerProvider('register')).error;
    if (!ok) {
      if (error is ApiException) setState(() => _serverErrors = error.fieldErrors);
      showMessage(context, error.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final submit = ref.watch(submitControllerProvider('register'));
    return Scaffold(
      appBar: AppBar(title: const Text('حساب جديد')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('نوع الحساب', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<UserRole>(
              segments: [
                for (final role in [UserRole.individual, UserRole.pharmacy, UserRole.organization])
                  ButtonSegment(value: role, label: Text(role.label)),
              ],
              selected: {_role},
              onSelectionChanged: (s) => setState(() => _role = s.first),
            ),
            if (_isOrg)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'حسابات الصيدليات والجمعيات تُفعّل بعد مراجعة الإدارة للترخيص.',
                  style: TextStyle(color: Colors.orange),
                ),
              ),
            const SizedBox(height: 16),
            if (_isOrg) ...[
              TextFormField(
                controller: _orgName,
                decoration: InputDecoration(
                  labelText: _role == UserRole.pharmacy ? 'اسم الصيدلية' : 'اسم الجمعية',
                  errorText: _serverErrors['organization_name'],
                ),
                validator: (v) => Validators.required(v, 'الاسم'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _license,
                decoration: InputDecoration(labelText: 'رقم الترخيص', errorText: _serverErrors['license_number']),
                validator: (v) => Validators.required(v, 'رقم الترخيص'),
              ),
              const SizedBox(height: 12),
              if (_role == UserRole.pharmacy) ...[
                TextFormField(
                  controller: _hours,
                  decoration: const InputDecoration(labelText: 'ساعات العمل', hintText: '9:00 - 22:00'),
                ),
                const SizedBox(height: 12),
              ],
              ImageField(
                value: _licenseFile,
                label: 'صورة الترخيص',
                onChanged: (f) => setState(() => _licenseFile = f),
              ),
              const SizedBox(height: 16),
            ],
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _firstName,
                    decoration: InputDecoration(
                      labelText: _isOrg ? 'اسم المسؤول' : 'الاسم',
                      errorText: _serverErrors['first_name'],
                    ),
                    validator: (v) => Validators.required(v, 'الاسم'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _lastName,
                    decoration: const InputDecoration(labelText: 'الكنية'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(labelText: 'البريد الإلكتروني', errorText: _serverErrors['email']),
              validator: Validators.email,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _password,
              obscureText: true,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(labelText: 'كلمة المرور', errorText: _serverErrors['password']),
              validator: Validators.password,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(labelText: 'رقم الهاتف'),
            ),
            const SizedBox(height: 12),
            TextFormField(controller: _address, decoration: const InputDecoration(labelText: 'العنوان')),
            const SizedBox(height: 12),
            LocationField(
              value: _location,
              label: _isOrg ? 'موقع المقر (مطلوب)' : 'موقعك (اختياري، للمطابقة القريبة)',
              errorText: _serverErrors['location'],
              onChanged: (p) => setState(() => _location = p),
            ),
            const SizedBox(height: 24),
            LoadingButton(label: 'إنشاء الحساب', icon: Icons.person_add, loading: submit.isLoading, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}
