import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/adhera_brand.dart';

Future<void> showDoseCelebration({
  required BuildContext context,
  required String message,
  required String subtitle,
}) {
  final bool reduceMotion =
      MediaQuery.maybeOf(context)?.disableAnimations ?? false;
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: message,
    barrierColor: Theme.of(context).colorScheme.scrim.withValues(alpha: 0.42),
    transitionDuration:
        reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
    pageBuilder: (
      BuildContext dialogContext,
      Animation<double> animation,
      Animation<double> secondaryAnimation,
    ) {
      return _DoseCelebrationOverlay(
        message: message,
        subtitle: subtitle,
        reduceMotion: reduceMotion,
      );
    },
    transitionBuilder: (
      BuildContext context,
      Animation<double> animation,
      Animation<double> secondaryAnimation,
      Widget child,
    ) {
      if (reduceMotion) {
        return child;
      }
      return FadeTransition(opacity: animation, child: child);
    },
  );
}

class _DoseCelebrationOverlay extends StatefulWidget {
  const _DoseCelebrationOverlay({
    required this.message,
    required this.subtitle,
    required this.reduceMotion,
  });

  final String message;
  final String subtitle;
  final bool reduceMotion;

  @override
  State<_DoseCelebrationOverlay> createState() =>
      _DoseCelebrationOverlayState();
}

class _DoseCelebrationOverlayState extends State<_DoseCelebrationOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.reduceMotion
          ? const Duration(milliseconds: 1100)
          : const Duration(milliseconds: 2100),
    );
    _controller.addStatusListener(_handleAnimationStatus);
    _controller.forward();
  }

  void _handleAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    _controller
      ..removeStatusListener(_handleAnimationStatus)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: SafeArea(
        child: Semantics(
          container: true,
          liveRegion: true,
          label: '${widget.message} ${widget.subtitle}',
          child: ExcludeSemantics(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (BuildContext context, Widget? child) {
                final double progress = _controller.value;
                final double entranceProgress = widget.reduceMotion
                    ? 1
                    : (progress / 0.24).clamp(0.0, 1.0).toDouble();
                final double scale = widget.reduceMotion
                    ? 1
                    : Curves.easeOutBack.transform(entranceProgress);
                return Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    if (!widget.reduceMotion)
                      CustomPaint(
                        key: const ValueKey<String>('dose-confetti'),
                        painter: _ConfettiPainter(progress: progress),
                      ),
                    Center(
                      child: Transform.scale(
                        scale: scale,
                        child: Container(
                          key: const ValueKey<String>('dose-celebration'),
                          constraints: const BoxConstraints(maxWidth: 320),
                          margin: const EdgeInsets.symmetric(horizontal: 28),
                          padding: const EdgeInsets.fromLTRB(28, 26, 28, 24),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                              color: colors.primary.withValues(alpha: 0.22),
                            ),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.18),
                                blurRadius: 28,
                                offset: const Offset(0, 14),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Container(
                                width: 76,
                                height: 76,
                                decoration: BoxDecoration(
                                  color: colors.primaryContainer,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.check_rounded,
                                  size: 48,
                                  color: colors.primary,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                widget.message,
                                textAlign: TextAlign.center,
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall
                                    ?.copyWith(
                                      color: colors.primary,
                                      fontWeight: FontWeight.w900,
                                    ),
                              ),
                              const SizedBox(height: 7),
                              Text(
                                widget.subtitle,
                                textAlign: TextAlign.center,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyLarge
                                    ?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter({required this.progress});

  final double progress;

  static const List<Color> _colors = <Color>[
    AdheraBrand.green700,
    AdheraBrand.green600,
    AdheraBrand.green500,
    AdheraBrand.green400,
    AdheraBrand.green200,
    Color(0xFFF4C95D),
    AdheraBrand.softYellow,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final double travel = Curves.easeOutCubic.transform(progress);
    final double fade = progress < 0.7
        ? 1
        : (1 - ((progress - 0.7) / 0.3)).clamp(0.0, 1.0).toDouble();
    final Offset origin = Offset(size.width / 2, size.height * 0.46);
    final Paint paint = Paint();

    for (int index = 0; index < 34; index++) {
      final double angle = (index / 34) * math.pi * 2;
      final double distance = 92 + (index % 7) * 19;
      final double horizontal = math.cos(angle) * distance * travel;
      final double vertical =
          math.sin(angle) * distance * travel + 145 * progress * progress;
      final Offset position = origin + Offset(horizontal, vertical);
      final double pieceWidth = 6 + (index % 3) * 2;
      final double pieceHeight = 10 + (index % 4) * 2;

      paint.color = _colors[index % _colors.length].withValues(alpha: fade);
      canvas.save();
      canvas.translate(position.dx, position.dy);
      canvas.rotate((index * 0.72) + progress * math.pi * 3);
      if (index.isEven) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: pieceWidth,
              height: pieceHeight,
            ),
            const Radius.circular(2),
          ),
          paint,
        );
      } else {
        canvas.drawCircle(Offset.zero, pieceWidth / 2, paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
