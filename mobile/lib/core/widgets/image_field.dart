import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

/// Picks one image (camera or gallery) and previews it.
class ImageField extends StatelessWidget {
  const ImageField({super.key, required this.value, required this.onChanged, this.label = 'إرفاق صورة'});

  final XFile? value;
  final ValueChanged<XFile?> onChanged;
  final String label;

  Future<void> _pick(BuildContext context) async {
    final source = kIsWeb
        ? ImageSource.gallery
        : await showModalBottomSheet<ImageSource>(
            context: context,
            builder: (context) => SafeArea(
              child: Wrap(children: [
                ListTile(
                  leading: const Icon(Icons.photo_camera),
                  title: const Text('الكاميرا'),
                  onTap: () => Navigator.pop(context, ImageSource.camera),
                ),
                ListTile(
                  leading: const Icon(Icons.photo_library),
                  title: const Text('المعرض'),
                  onTap: () => Navigator.pop(context, ImageSource.gallery),
                ),
              ]),
            ),
          );
    if (source == null) return;
    final file = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 80);
    if (file != null) onChanged(file);
  }

  @override
  Widget build(BuildContext context) {
    if (value == null) {
      return OutlinedButton.icon(
        onPressed: () => _pick(context),
        icon: const Icon(Icons.add_a_photo_outlined),
        label: Text(label),
      );
    }
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: FutureBuilder<Uint8List>(
            future: value!.readAsBytes(),
            builder: (_, snapshot) => snapshot.hasData
                ? Image.memory(snapshot.data!, width: 72, height: 72, fit: BoxFit.cover)
                : const SizedBox(width: 72, height: 72),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(value!.name, overflow: TextOverflow.ellipsis)),
        IconButton(onPressed: () => onChanged(null), icon: const Icon(Icons.close), tooltip: 'إزالة'),
      ],
    );
  }
}
