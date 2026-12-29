import 'dart:ui';
import 'package:flutter/material.dart';

/// Screen-sized colour wash, so panels side by side line up seamlessly.
class GlassBackground extends StatelessWidget {
  const GlassBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final size = MediaQuery.sizeOf(context);
    Widget blob(Alignment at, Color color) => DecoratedBox(
        decoration: BoxDecoration(
            gradient: RadialGradient(center: at, radius: 0.9, colors: [
          color.withValues(alpha: dark ? 0.30 : 0.45),
          color.withValues(alpha: 0),
        ])));
    return ClipRect(
      child: Stack(children: [
        Positioned.fill(
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minWidth: size.width,
            maxWidth: size.width,
            minHeight: size.height,
            maxHeight: size.height,
            child: ColoredBox(
              color: dark ? const Color(0xFF0B1116) : const Color(0xFFEEF3F8),
              child: Stack(fit: StackFit.expand, children: [
                blob(const Alignment(-0.9, -0.8), const Color(0xFF2DD4BF)),
                blob(const Alignment(0.9, -0.2), const Color(0xFF818CF8)),
                blob(const Alignment(-0.3, 1.0), const Color(0xFFF9A8D4)),
              ]),
            ),
          ),
        ),
        child,
      ]),
    );
  }
}

/// Frosted panel: blurs what is behind it, with a light rim.
class Glass extends StatelessWidget {
  const Glass({super.key, required this.child, this.radius = 28});
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final shape = BorderRadius.circular(radius);
    Color white(double a) => Colors.white.withValues(alpha: a);
    return ClipRRect(
      borderRadius: shape,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: shape,
            border: Border.all(color: white(dark ? 0.16 : 0.8)),
            gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [white(dark ? 0.12 : 0.70), white(dark ? 0.04 : 0.35)]),
          ),
          child: Material(type: MaterialType.transparency, child: child),
        ),
      ),
    );
  }
}

class GlassScaffold extends StatelessWidget {
  const GlassScaffold(
      {super.key, this.appBar, this.body, this.floatingActionButton});
  final PreferredSizeWidget? appBar;
  final Widget? body, floatingActionButton;

  @override
  Widget build(BuildContext context) => GlassBackground(
        child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: appBar,
            body: body,
            floatingActionButton: floatingActionButton),
      );
}
