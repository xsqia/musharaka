import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/config/env.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/image_field.dart';
import '../../../core/widgets/map_widgets.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/data/app_user.dart';
import '../../auth/data/auth_repository.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider)!;
    final avatar = Env.mediaUrl(user.avatar);
    return Scaffold(
      appBar: AppBar(title: const Text('حسابي')),
      body: ListView(
        children: [
          const SizedBox(height: 24),
          Center(
            child: CircleAvatar(
              radius: 44,
              backgroundImage: avatar == null ? null : NetworkImage(avatar),
              child: avatar == null ? const Icon(Icons.person, size: 44) : null,
            ),
          ),
          const SizedBox(height: 12),
          Text(user.displayName, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
          Text(user.email, textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54)),
          const SizedBox(height: 8),
          Center(
            child: Chip(
              avatar: Icon(user.isVerified ? Icons.verified : Icons.hourglass_top,
                  color: user.isVerified ? AppColors.primary : AppColors.warning, size: 18),
              label: Text('${user.role.label} • ${user.isVerified ? 'موثّق' : 'بانتظار التوثيق'}'),
            ),
          ),
          if (!user.isVerified && user.verificationNote.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text('ملاحظة الإدارة: ${user.verificationNote}',
                  textAlign: TextAlign.center, style: const TextStyle(color: Colors.red)),
            ),
          const Divider(height: 32),
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: const Text('تعديل البيانات'),
            onTap: () => context.push('/profile/edit'),
          ),
          ListTile(
            leading: const Icon(Icons.lock_outline),
            title: const Text('تغيير كلمة المرور'),
            onTap: () => context.push('/profile/password'),
          ),
          if (user.canDonate) ...[
            ListTile(
              leading: const Icon(Icons.inventory_2_outlined),
              title: const Text('مواردي'),
              onTap: () => context.push('/my/resources'),
            ),
            ListTile(
              leading: const Icon(Icons.medication_outlined),
              title: const Text('أدويتي'),
              onTap: () => context.push('/my/medications'),
            ),
            ListTile(
              leading: const Icon(Icons.favorite_border),
              title: const Text('قائمة الرغبات'),
              onTap: () => context.push('/wishlist'),
            ),
          ],
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text('تسجيل الخروج', style: TextStyle(color: Colors.red)),
            onTap: () async {
              if (await confirm(context, 'تسجيل الخروج؟', action: 'خروج')) {
                await ref.read(authControllerProvider.notifier).signOut();
              }
            },
          ),
        ],
      ),
    );
  }
}

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final AppUser _user = ref.read(currentUserProvider)!;
  late final _firstName = TextEditingController(text: _user.firstName);
  late final _lastName = TextEditingController(text: _user.lastName);
  late final _phone = TextEditingController(text: _user.phone);
  late final _address = TextEditingController(text: _user.address);
  late final _hours = TextEditingController(text: _user.workingHours ?? '');
  late LatLng? _location = _user.location;
  XFile? _avatar;

  @override
  void dispose() {
    for (final c in [_firstName, _lastName, _phone, _address, _hours]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await ref.read(submitControllerProvider('profile').notifier).run(
          () => ref.read(authControllerProvider.notifier).updateProfile(
                firstName: _firstName.text.trim(),
                lastName: _lastName.text.trim(),
                phone: _phone.text.trim(),
                address: _address.text.trim(),
                location: _location,
                workingHours: _user.isPharmacy ? _hours.text.trim() : null,
                avatar: _avatar,
              ),
        );
    if (!mounted) return;
    if (ok) {
      showMessage(context, 'تم حفظ التعديلات.');
      context.pop();
    } else {
      showMessage(context, ref.read(submitControllerProvider('profile')).error.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final submit = ref.watch(submitControllerProvider('profile'));
    return Scaffold(
      appBar: AppBar(title: const Text('تعديل البيانات')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            ImageField(value: _avatar, label: 'تغيير الصورة الشخصية', onChanged: (f) => setState(() => _avatar = f)),
            const SizedBox(height: 12),
            TextFormField(
              controller: _firstName,
              decoration: const InputDecoration(labelText: 'الاسم'),
              validator: (v) => Validators.required(v, 'الاسم'),
            ),
            const SizedBox(height: 12),
            TextFormField(controller: _lastName, decoration: const InputDecoration(labelText: 'الكنية')),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(labelText: 'الهاتف'),
            ),
            const SizedBox(height: 12),
            TextFormField(controller: _address, decoration: const InputDecoration(labelText: 'العنوان')),
            const SizedBox(height: 12),
            if (_user.isPharmacy) ...[
              TextFormField(controller: _hours, decoration: const InputDecoration(labelText: 'ساعات العمل')),
              const SizedBox(height: 12),
            ],
            LocationField(value: _location, onChanged: (p) => setState(() => _location = p)),
            const SizedBox(height: 24),
            LoadingButton(label: 'حفظ', loading: submit.isLoading, onPressed: _save),
          ],
        ),
      ),
    );
  }
}

class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _old = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    for (final c in [_old, _new, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await ref
        .read(submitControllerProvider('password').notifier)
        .run(() => ref.read(authRepositoryProvider).changePassword(_old.text, _new.text));
    if (!mounted) return;
    if (ok) {
      showMessage(context, 'تم تغيير كلمة المرور.');
      context.pop();
    } else {
      showMessage(context, ref.read(submitControllerProvider('password')).error.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final submit = ref.watch(submitControllerProvider('password'));
    return Scaffold(
      appBar: AppBar(title: const Text('تغيير كلمة المرور')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextFormField(
              controller: _old,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'كلمة المرور الحالية'),
              validator: (v) => Validators.required(v, 'كلمة المرور الحالية'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _new,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'كلمة المرور الجديدة'),
              validator: Validators.password,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _confirm,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'تأكيد كلمة المرور'),
              validator: (v) => v != _new.text ? 'كلمتا المرور غير متطابقتين' : null,
            ),
            const SizedBox(height: 24),
            LoadingButton(label: 'تغيير', loading: submit.isLoading, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
