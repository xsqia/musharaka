import 'package:flutter/material.dart';

import '../config/env.dart';

class AppImage extends StatelessWidget {
  const AppImage({super.key, required this.url, this.height, this.width, this.icon = Icons.image_outlined});

  final String? url;
  final double? height;
  final double? width;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final resolved = Env.mediaUrl(url);
    final placeholder = Container(
      height: height,
      width: width,
      color: Colors.green.shade50,
      child: Icon(icon, color: Colors.green.shade300, size: 36),
    );
    if (resolved == null) return placeholder;
    return Image.network(
      resolved,
      height: height,
      width: width,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => placeholder,
    );
  }
}
