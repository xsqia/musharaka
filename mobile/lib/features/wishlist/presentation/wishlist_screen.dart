import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/feedback.dart';
import '../../resources/application/resource_providers.dart';
import '../application/wishlist_controller.dart';

class WishlistScreen extends ConsumerWidget {
  const WishlistScreen({super.key});

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final result = await showModalBottomSheet<({int? category, String keyword, int radius})>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _AddWishSheet(),
    );
    if (result == null) return;
    try {
      await ref
          .read(wishlistControllerProvider.notifier)
          .add(categoryId: result.category, keyword: result.keyword, radiusKm: result.radius);
      if (context.mounted) showMessage(context, 'سنعلمك فور توفر ما تبحث عنه بالقرب منك.');
    } catch (error) {
      if (context.mounted) showMessage(context, error.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(wishlistControllerProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('قائمة الرغبات')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'wish-add',
        onPressed: () => _add(context, ref),
        icon: const Icon(Icons.add_alert),
        label: const Text('تنبيه جديد'),
      ),
      body: AsyncValueView(
        value: items,
        onRetry: () => ref.invalidate(wishlistControllerProvider),
        data: (list) => list.isEmpty
            ? const EmptyState(
                icon: Icons.favorite_border,
                message: 'أضف ما تحتاجه (مثلاً "كرسي متحرك" أو اسم دواء)\nوسنرسل لك إشعاراً عند توفره قريباً منك.',
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final item = list[i];
                  return Card(
                    child: ListTile(
                      leading: Switch(
                        value: item.isActive,
                        onChanged: (_) => ref.read(wishlistControllerProvider.notifier).toggle(item),
                      ),
                      title: Text(item.label),
                      subtitle: Text('ضمن ${item.radiusKm} كم'),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          try {
                            await ref.read(wishlistControllerProvider.notifier).remove(item.id);
                          } catch (error) {
                            if (context.mounted) showMessage(context, error.toString(), error: true);
                          }
                        },
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _AddWishSheet extends ConsumerStatefulWidget {
  const _AddWishSheet();

  @override
  ConsumerState<_AddWishSheet> createState() => _AddWishSheetState();
}

class _AddWishSheetState extends ConsumerState<_AddWishSheet> {
  final _keyword = TextEditingController();
  int? _category;
  double _radius = 10;
  String? _error;

  @override
  void dispose() {
    _keyword.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider).valueOrNull ?? const [];
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('ما الذي تبحث عنه؟', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          TextField(
            controller: _keyword,
            decoration: InputDecoration(labelText: 'كلمة مفتاحية أو اسم دواء', errorText: _error),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int?>(
            initialValue: _category,
            decoration: const InputDecoration(labelText: 'التصنيف'),
            items: [
              const DropdownMenuItem(value: null, child: Text('أي تصنيف (يشمل الأدوية)')),
              for (final c in categories) DropdownMenuItem(value: c.id, child: Text(c.name)),
            ],
            onChanged: (v) => setState(() => _category = v),
          ),
          const SizedBox(height: 12),
          Text('ضمن ${_radius.round()} كم'),
          Slider(value: _radius, min: 1, max: 50, divisions: 49, onChanged: (v) => setState(() => _radius = v)),
          FilledButton(
            onPressed: () {
              if (_keyword.text.trim().isEmpty && _category == null) {
                setState(() => _error = 'أدخل كلمة أو اختر تصنيفاً');
                return;
              }
              Navigator.pop(context, (category: _category, keyword: _keyword.text.trim(), radius: _radius.round()));
            },
            child: const Text('حفظ التنبيه'),
          ),
        ],
      ),
    );
  }
}
