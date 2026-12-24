import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

const mint = Color(0xFF39ECC0);
const amber = Color(0xFFFFC367);

ThemeData stadiumTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: mint,
        brightness: Brightness.dark,
      ).copyWith(
        primary: mint,
        onPrimary: const Color(0xFF022B21),
        surface: const Color(0xFF11231F),
        onSurface: const Color(0xFFF4FAF7),
        onSurfaceVariant: const Color(0xFFB2C8C0),
        outline: const Color(0xFF527069),
      );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    scaffoldBackgroundColor: const Color(0xFF071410),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF0C1B18),
      scrolledUnderElevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xEA142824),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF35514A)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: shape,
        minimumSize: const Size(0, 48),
        textStyle: const TextStyle(
          fontFamily: "Roboto",
          fontWeight: FontWeight.w800,
          letterSpacing: .4,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: shape,
        minimumSize: const Size(0, 48),
      ),
    ),
  );
}

class Stadium extends StatelessWidget {
  const Stadium({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      const IgnorePointer(
        child: RepaintBoundary(child: CustomPaint(painter: _Pitch())),
      ),
      IgnorePointer(
        child: RepaintBoundary(
          child: TweenAnimationBuilder<double>(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 1350),
            tween: Tween(begin: 0.0, end: 1.0),
            builder: (_, value, _) => CustomPaint(painter: _Lights(value)),
          ),
        ),
      ),
      child,
    ],
  );
}

class StadiumTitle extends StatelessWidget {
  const StadiumTitle({super.key});
  @override
  Widget build(BuildContext context) => const Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      CustomPaint(size: Size(32, 36), painter: _Crest()),
      Text(
        'F-order',
        style: TextStyle(
          fontSize: 34,
          height: 1.2,
          letterSpacing: -1.5,
          fontWeight: FontWeight.w900,
          shadows: [Shadow(blurRadius: 12, color: Colors.black)],
        ),
      ),
    ],
  );
}

class _Crest extends CustomPainter {
  const _Crest();
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round
      ..color = mint;
    canvas.drawPath(
      Path()
        ..moveTo(3, 2)
        ..lineTo(29, 2)
        ..lineTo(29, 21)
        ..quadraticBezierTo(29, 29, 16, 34)
        ..quadraticBezierTo(3, 29, 3, 21)
        ..close(),
      line,
    );
    canvas.drawLine(const Offset(3, 17), const Offset(29, 17), line);
    canvas.drawCircle(const Offset(16, 17), 5, line);
    canvas.drawRect(const Rect.fromLTWH(10, 2, 12, 5), line);
    canvas.drawRect(const Rect.fromLTWH(11, 26, 10, 3), line);
  }

  @override
  bool shouldRepaint(_Crest old) => false;
}

class _Pitch extends CustomPainter {
  const _Pitch();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final bounds = Offset.zero & size;
    final brush = Paint();
    canvas.drawRect(
      bounds,
      brush
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF06101B),
            Color(0xFF19363B),
            Color(0xFF113F2E),
            Color(0xFF071B14),
            Color(0xFF04110D),
          ],
          stops: [0, .11, .19, .48, 1],
        ).createShader(bounds),
    );
    brush.shader = null;
    final rng = math.Random(14);
    final horizon = math.min(h * .21, 166.0);
    for (var row = 0; row < 12; row++) {
      final y = horizon - 55 + row * 4;
      final tier = Path()
        ..moveTo(0, y - 30)
        ..quadraticBezierTo(w / 2, y + 27, w, y - 30)
        ..lineTo(w, y - 23)
        ..quadraticBezierTo(w / 2, y + 34, 0, y - 23)
        ..close();
      canvas.drawPath(
        tier,
        brush
          ..color = row % 4 == 0
              ? const Color(0xFF244442)
              : const Color(0xFF0B1C20),
      );
      for (double x = 0; x < w; x += 4) {
        final t = x / w;
        canvas.drawCircle(
          Offset(x, y - 30 + 114 * t * (1 - t) + rng.nextDouble() * 3),
          rng.nextDouble() + .25,
          brush..color = Color.fromRGBO(191, 245, 231, rng.nextDouble() * .35),
        );
      }
    }
    // Mowing bands and short blades are painted once, independently of the lights.
    final turf = Rect.fromLTRB(0, horizon, w, h);
    canvas.save();
    canvas.clipRect(turf);
    for (int i = -5; i < 5; i += 2) {
      canvas.drawPath(
        Path()
          ..moveTo(w * (.5 + i * .1), horizon)
          ..lineTo(w * (.5 + (i + 1) * .1), horizon)
          ..lineTo(w * (.5 + (i + 1) * .3), h)
          ..lineTo(w * (.5 + i * .3), h)
          ..close(),
        brush..color = const Color(0x135AA478),
      );
    }
    brush.strokeWidth = 1;
    for (int i = 0; i < math.min(w * h / 25, 30000); i++) {
      final p = Offset(
        rng.nextDouble() * w,
        horizon + rng.nextDouble() * turf.height,
      );
      canvas.drawLine(
        p,
        p + Offset(rng.nextDouble() * 2 - 1, -rng.nextDouble() * 3),
        brush
          ..color = i.isEven
              ? const Color(0x1B82C790)
              : const Color(0x40000B08),
      );
    }
    brush
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0x22CFFFEA);
    canvas.drawLine(Offset(0, h * .6), Offset(w, h * .6), brush);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w / 2, h * .6),
        width: w * .48,
        height: w * .26,
      ),
      brush,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Pitch old) => false;
}

class _Lights extends CustomPainter {
  const _Lights(this.progress);
  final double progress;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    for (final right in [false, true]) {
      final t = Curves.easeOutCubic.transform(
        ((progress - (right ? .18 : 0)) / .82).clamp(0.0, 1.0),
      );
      canvas.save();
      if (right) {
        canvas.translate(w, 0);
        canvas.scale(-1, 1);
      }
      final origin = Offset(w * .135, 20);
      final end = Offset(w * .46, 208);
      canvas.drawPath(
        Path()
          ..moveTo(origin.dx - 22, 10)
          ..lineTo(origin.dx + 22, 29)
          ..lineTo(w * .85, 211)
          ..lineTo(w * .05, 210)
          ..close(),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomCenter,
            colors: [
              Color.fromRGBO(212, 244, 255, .31 * t),
              Colors.transparent,
            ],
          ).createShader(Rect.fromPoints(origin, end)),
      );
      final glow = Rect.fromCircle(center: origin, radius: 126);
      canvas.drawRect(
        glow,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Color.fromRGBO(235, 251, 255, .92 * t),
              Color.fromRGBO(144, 214, 255, .26 * t),
              Colors.transparent,
            ],
            stops: const [0, .32, 1],
          ).createShader(glow),
      );
      canvas.translate(origin.dx, origin.dy);
      canvas.rotate(.35);
      for (int x = -4; x <= 4; x++) {
        for (int y = -1; y <= 1; y++) {
          canvas.drawCircle(
            Offset(x * 6, y * 5),
            1.9,
            Paint()..color = Colors.white.withValues(alpha: t),
          );
        }
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Lights old) => old.progress != progress;
}
