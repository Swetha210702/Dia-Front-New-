import 'package:flutter/material.dart';

import 'design.dart' show logoBackground;

/// One canonical logo and background for sign-in, navigation and documents.
const dietogramsLogoAsset = 'assets/dietograms-logo.png';

class DietogramsLogo extends StatelessWidget {
  const DietogramsLogo({
    super.key,
    this.width,
    this.height,
    this.alignment = Alignment.center,
  });
  final double? width, height;
  final Alignment alignment;
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Dietograms · Nutrition Intelligence',
    image: true,
    child: ColoredBox(
      color: logoBackground,
      child: Image.asset(
        dietogramsLogoAsset,
        width: width,
        height: height,
        fit: BoxFit.contain,
        alignment: alignment,
        excludeFromSemantics: true,
      ),
    ),
  );
}
