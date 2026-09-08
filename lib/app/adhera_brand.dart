import 'package:flutter/material.dart';

abstract final class AdheraBrand {
  static const String name = 'AdheRaly';
  static const String logoAsset = 'assets/branding/adhera_logo.png';

  static const Color green700 = Color(0xFF2F641F);
  static const Color green600 = Color(0xFF3E7B27);
  static const Color green500 = Color(0xFF55A037);
  static const Color green400 = Color(0xFF6DA94E);
  static const Color green200 = Color(0xFFA5C38E);
  static const Color cream = Color(0xFFFFFDF4);
  static const Color softYellow = Color(0xFFFAFDD6);
}

class AdheraLogo extends StatelessWidget {
  const AdheraLogo({this.size = 96, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: AdheraBrand.name,
      child: Image.asset(
        AdheraBrand.logoAsset,
        width: size,
        height: size * 0.875,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        excludeFromSemantics: true,
      ),
    );
  }
}

class AdheraWordmark extends StatelessWidget {
  const AdheraWordmark({this.compact = false, super.key});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        AdheraLogo(size: compact ? 38 : 54),
        SizedBox(width: compact ? 7 : 10),
        Text(
          AdheraBrand.name,
          style: (compact
                  ? Theme.of(context).textTheme.titleLarge
                  : Theme.of(context).textTheme.headlineSmall)
              ?.copyWith(
            color: colors.primary,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.5,
          ),
        ),
      ],
    );
  }
}

class AdheraBackground extends StatelessWidget {
  const AdheraBackground({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            colors.surface,
            dark ? colors.surfaceContainerLow : AdheraBrand.softYellow,
          ],
          stops: const <double>[0.0, 1.0],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          PositionedDirectional(
            end: -28,
            bottom: 18,
            child: IgnorePointer(
              child: Icon(
                Icons.eco_outlined,
                size: 170,
                color: colors.primary.withValues(alpha: dark ? 0.08 : 0.1),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}
