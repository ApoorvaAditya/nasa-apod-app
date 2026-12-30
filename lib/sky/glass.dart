import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:nasa_apod_app/theme/tokens.dart';

/// Raised things are glass: the ground colour, mostly opaque, over a blur, with a
/// faint white edge. The picture shows through.
class Glass extends StatelessWidget {
  const Glass({super.key, required this.child, this.radius = Radii.pill, this.opacity = .8, this.padding});

  final Widget child;
  final double radius;
  final double opacity;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: Sky.deep.withValues(alpha: opacity),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: Colors.white.withValues(alpha: .09)),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// A glass close button that pops the current route.
class GlassCloseButton extends StatelessWidget {
  const GlassCloseButton({super.key});

  @override
  Widget build(BuildContext context) {
    return Glass(
      child: IconButton(
        tooltip: 'Close',
        icon: const Icon(Icons.close),
        onPressed: () => Navigator.of(context).pop(),
      ),
    );
  }
}

/// A small rounded label, optionally tappable.
class Chip2 extends StatelessWidget {
  const Chip2({super.key, required this.label, this.icon, this.dot, this.onTap, this.filled});

  final String label;
  final IconData? icon;
  final Color? dot;
  final Color? filled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Widget body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.s),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot != null) ...[
            Container(width: Sizes.dot, height: Sizes.dot, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
            const SizedBox(width: Space.gap),
          ],
          if (icon != null) ...[Icon(icon, size: Sizes.iconSm, color: Sky.ink), const SizedBox(width: Space.gap)],
          Text(label, style: const TextStyle(fontSize: TextSize.label, color: Sky.ink, fontWeight: FontWeight.w500)),
        ],
      ),
    );
    final Widget chip = filled != null
        ? DecoratedBox(
            decoration: BoxDecoration(color: filled, borderRadius: BorderRadius.circular(Radii.pill)),
            child: body,
          )
        : Glass(opacity: .55, child: body);
    if (onTap == null) return chip;
    return Semantics(
      button: true,
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: chip),
    );
  }
}
