import 'dart:math' as math;

import 'package:flutter/material.dart';

// Colours and geometry follow the supplied CSS fruit artwork in the original
// website's reference-fruits.css. The shapes are painted directly by Flutter.
enum FruitKind { apple, pear, orange, grapes, lemon }

class FruitArt extends StatelessWidget {
  const FruitArt(this.kind, {super.key, this.size = 32});
  final FruitKind kind;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _FruitPainter(kind)),
    ),
  );
}

class _FruitPainter extends CustomPainter {
  const _FruitPainter(this.kind);
  final FruitKind kind;

  void shape(Canvas canvas, Path path, Color colour, {Color? shade}) {
    canvas.drawPath(path, Paint()..color = colour);
    if (shade != null) {
      canvas.save();
      canvas.clipPath(path);
      canvas.drawPath(
        path.shift(const Offset(.9, -.9)),
        Paint()
          ..color = shade
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
      canvas.restore();
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.black
        ..style = PaintingStyle.stroke
        ..strokeWidth = .65
        ..strokeJoin = StrokeJoin.round,
    );
  }

  void leaf(Canvas canvas, Offset at) {
    final path = Path()
      ..moveTo(at.dx, at.dy)
      ..quadraticBezierTo(at.dx - 2, at.dy - 10, at.dx + 9, at.dy - 9)
      ..quadraticBezierTo(at.dx + 11, at.dy, at.dx, at.dy)
      ..close();
    shape(canvas, path, const Color(0xff539e3d));
    canvas.drawLine(
      at,
      at + const Offset(7, -7),
      Paint()
        ..color = const Color(0xff437512)
        ..strokeWidth = .7,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 32, size.height / 32);
    switch (kind) {
      case FruitKind.apple:
        final body = Path()
          ..addRRect(
            RRect.fromRectAndCorners(
              const Rect.fromLTWH(1.38, 5, 27.6, 23),
              topLeft: const Radius.circular(9.2),
              topRight: const Radius.circular(9.2),
              bottomLeft: const Radius.circular(13.8),
              bottomRight: const Radius.circular(13.8),
            ),
          );
        final lobes = Path()
          ..addOval(const Rect.fromLTWH(2.76, 3.7, 18.86, 12.65))
          ..addOval(const Rect.fromLTWH(9.66, 3.7, 18.86, 12.65));
        shape(
          canvas,
          Path.combine(PathOperation.union, body, lobes),
          const Color(0xffff4355),
          shade: const Color(0xffcc1022),
        );
        shape(
          canvas,
          Path()..addRect(const Rect.fromLTWH(15.18, 1.4, .92, 4.6)),
          const Color(0xffa52a2a),
        );
      case FruitKind.orange:
        shape(
          canvas,
          Path()..addOval(const Rect.fromLTWH(1.38, 4.14, 25.76, 25.76)),
          const Color(0xffffb526),
          shade: const Color(0xffcc8a0c),
        );
        leaf(canvas, const Offset(15.5, 6.5));
      case FruitKind.pear:
        canvas.save();
        canvas.translate(15.18, 17.94);
        canvas.rotate(-math.pi / 4);
        canvas.translate(-15.18, -17.94);
        shape(
          canvas,
          Path()..addRRect(
            RRect.fromRectAndCorners(
              const Rect.fromLTWH(2.76, 5.52, 24.84, 24.84),
              topLeft: const Radius.circular(12.42),
              topRight: const Radius.circular(3.73),
              bottomLeft: const Radius.circular(12.42),
              bottomRight: const Radius.circular(12.42),
            ),
          ),
          const Color(0xffd7c322),
          shade: const Color(0xffc3b11f),
        );
        canvas.translate(26.68, 6.9);
        canvas.rotate(math.pi / 4);
        shape(
          canvas,
          Path()..addRect(const Rect.fromLTWH(-.46, -2.3, .92, 4.6)),
          const Color(0xffa52a2a),
        );
        canvas.restore();
      case FruitKind.lemon:
        canvas.save();
        canvas.translate(16, 16);
        canvas.rotate(math.pi * 1.25);
        shape(
          canvas,
          Path()..addRRect(
            RRect.fromRectAndCorners(
              const Rect.fromLTWH(-11.73, -11.73, 23.46, 23.46),
              topLeft: const Radius.circular(12),
              bottomRight: const Radius.circular(12),
              topRight: const Radius.circular(3.5),
              bottomLeft: const Radius.circular(3.5),
            ),
          ),
          const Color(0xffffe135),
          shade: const Color(0xffccb42a),
        );
        canvas.restore();
      case FruitKind.grapes:
        canvas.scale(.82);
        canvas.translate(3, 1);
        leaf(canvas, const Offset(12, 4));
        const berries = [
          Offset(9, 7),
          Offset(19, 8),
          Offset(6, 17),
          Offset(16, 18),
          Offset(25, 17),
          Offset(11, 27),
          Offset(21, 27),
          Offset(16, 34),
        ];
        for (final (index, center) in berries.indexed) {
          final bounds = Rect.fromCircle(
            center: center,
            radius: index == 7 ? 5 : 6,
          );
          canvas.drawOval(
            bounds,
            Paint()
              ..shader = const RadialGradient(
                center: Alignment(-.4, -.5),
                colors: [
                  Color(0xffb4a0c6),
                  Color(0xff85689c),
                  Color(0xff614576),
                ],
                stops: [0, .55, 1],
              ).createShader(bounds),
          );
          canvas.drawOval(
            bounds,
            Paint()
              ..color = Colors.black
              ..style = PaintingStyle.stroke
              ..strokeWidth = .65,
          );
        }
    }
  }

  @override
  bool shouldRepaint(_FruitPainter oldDelegate) => oldDelegate.kind != kind;
}

class FruitLoader extends StatefulWidget {
  const FruitLoader({super.key, this.label = 'Loading…'});
  final String label;
  @override
  State<FruitLoader> createState() => _FruitLoaderState();
}

class _FruitLoaderState extends State<FruitLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller;
  @override
  void initState() {
    super.initState();
    controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.stop();
      controller.value = 0;
    } else {
      controller.repeat();
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    label: widget.label,
    child: ExcludeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 34,
            child: AnimatedBuilder(
              animation: controller,
              builder: (context, _) => Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 9,
                children: [
                  for (final (index, fruit) in [
                    FruitKind.apple,
                    FruitKind.orange,
                    FruitKind.grapes,
                  ].indexed)
                    SizedBox(
                      width: 25,
                      child: Transform.translate(
                        offset: Offset(0, _bob(controller.value, index)),
                        child: Center(child: FruitArt(fruit, size: 17)),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 7),
          Text(
            widget.label,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    ),
  );

  double _bob(double value, int index) {
    if (MediaQuery.disableAnimationsOf(context)) return 0;
    final phase = (value - index * .16 / 1.5) % 1;
    if (phase > .65) return 0;
    final progress = phase < .3 ? phase / .3 : (.65 - phase) / .35;
    return -4 * Curves.easeInOut.transform(progress.clamp(0, 1));
  }
}

class LoginFruitIllustration extends StatelessWidget {
  const LoginFruitIllustration({super.key});
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ExcludeSemantics(
      child: SizedBox(
        width: 380,
        height: 250,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 60,
              top: 20,
              child: Transform.rotate(
                angle: -7 * math.pi / 180,
                child: Container(
                  width: 230,
                  height: 210,
                  padding: const EdgeInsets.all(27),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    border: Border.all(color: theme.colorScheme.outline),
                    borderRadius: BorderRadius.circular(13),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x08395428),
                        blurRadius: 40,
                        offset: Offset(0, 15),
                      ),
                    ],
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      width: 174,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'THE DAILY BALANCE',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 7,
                              letterSpacing: 1.8,
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'Good plans start\nwith good care.',
                            style: TextStyle(
                              fontFamily: 'Lato',
                              fontSize: 22,
                              height: 1.15,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          const SizedBox(height: 15),
                          SizedBox(
                            height: 50,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                for (final (index, height) in [
                                  20.0,
                                  30.0,
                                  38.0,
                                  43.0,
                                  50.0,
                                ].indexed)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: Container(
                                      width: 25,
                                      height: height,
                                      decoration: BoxDecoration(
                                        color: index == 4
                                            ? const Color(0xff7aa566)
                                            : const Color(0xffdce6cd),
                                        borderRadius:
                                            const BorderRadius.vertical(
                                              top: Radius.circular(4),
                                            ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 15 - 28.8,
              top: 160 - 28.8,
              child: Transform.rotate(
                angle: -math.pi / 18,
                child: const FruitArt(FruitKind.apple, size: 89.6),
              ),
            ),
            Positioned(
              right: 35 - 38.4,
              top: 80 - 38.4,
              child: Transform.rotate(
                angle: 8 * math.pi / 180,
                child: const FruitArt(FruitKind.pear, size: 108.8),
              ),
            ),
            const Positioned(
              right: 65 - 16,
              top: 190 - 16,
              child: FruitArt(FruitKind.orange, size: 64),
            ),
          ],
        ),
      ),
    );
  }
}
