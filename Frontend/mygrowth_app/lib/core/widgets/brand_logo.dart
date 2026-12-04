import 'package:flutter/material.dart';

/// MyGrowth logo used across the app's branding surfaces.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Image.asset(
      isDark
          ? 'assets/images/app_logo_dark.png'
          : 'assets/images/app_logo_light.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      semanticLabel: 'MyGrowth logo',
    );
  }
}
