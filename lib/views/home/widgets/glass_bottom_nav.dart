import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Bottom tab panel: pill/stadium shape, dark charcoal background.
/// Active tab = circular lighter background + white icon; inactive = grey icon only.
/// Feed tab uses custom SVG from images/navIcons/feed.svg.
class GlassBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const GlassBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  static const _materialIcons = [
    Icons.home_rounded,
    Icons.emoji_events_rounded,
    null, // Feed = custom SVG
    Icons.search_rounded,
    Icons.person_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Container(
          height: 64,
          decoration: BoxDecoration(
            color: const Color(0xFF1C1C1E),
            borderRadius: BorderRadius.circular(32),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.35),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(_materialIcons.length, (index) {
              final isSelected = currentIndex == index;
              final color = isSelected ? Colors.white : const Color(0xFF8E8E93);
              return GestureDetector(
                onTap: () => onTap(index),
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 48,
                  height: 48,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: isSelected ? const Color(0xFF2C2C2E) : Colors.transparent,
                    shape: BoxShape.circle,
                    border: isSelected
                        ? Border.all(width: 1, color: const Color(0x29696969))
                        : null,
                  ),
                  child: Center(
                    child: index == 2
                        ? SvgPicture.asset(
                            'images/navIcons/feed.svg',
                            width: 24,
                            height: 24,
                            colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
                          )
                        : Icon(
                            _materialIcons[index]!,
                            size: 24,
                            color: color,
                          ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
