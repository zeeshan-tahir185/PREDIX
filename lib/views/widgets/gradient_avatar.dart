// import 'package:flutter/material.dart';
// import '../../core/constants/app_colors.dart';
//
// class GradientAvatar extends StatelessWidget {
//   final String seed;
//   final double size;
//   final Widget? child;
//
//   const GradientAvatar({
//     super.key,
//     required this.seed,
//     this.size = 40,
//     this.child,
//   });
//
//   @override
//   Widget build(BuildContext context) {
//     // Deterministically pick a gradient based on the seed (e.g., username or address)
//     final int index = seed.hashCode.abs() % AppColors.avatarGradients.length;
//     final gradient = AppColors.avatarGradients[index];
//
//     return Container(
//       width: size,
//       height: size,
//       decoration: BoxDecoration(
//         shape: BoxShape.circle,
//         gradient: gradient,
//       ),
//       alignment: Alignment.center,
//       // child: child ?? (size >= 40
//       //     ? const Icon(
//       //         Icons.person,
//       //         color: Colors.white,
//       //         size: 24, // Reasonable size for default icon
//       //       )
//       //     : null), // Hide icon if too small unless provided
//     );
//   }
// }

import 'dart:ui';
import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

class GradientAvatar extends StatelessWidget {
  final String seed;
  final double size;
  final Widget? child;

  const GradientAvatar({
    super.key,
    required this.seed,
    this.size = 40,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    // Deterministic selection based on seed
    final int index = seed.hashCode.abs() % AppColors.meshPalettes.length;
    final colors = AppColors.meshPalettes[index];

    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.black, // Background fallback
      ),
      child: Stack(
        children: [
          // Layer 1: Base Color
          Container(color: colors[0].withOpacity(0.8)),

          // Layer 2: Top Left Spot
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-0.8, -06),
                  radius: 1.2,
                  colors: [colors[1], Colors.transparent],
                ),
              ),
            ),
          ),

          // Layer 3: Bottom Right Spot
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0.8, 0.8),
                  radius: 1.0,
                  colors: [colors[2], Colors.transparent],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
