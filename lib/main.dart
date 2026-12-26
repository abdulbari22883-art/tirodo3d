import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

void main() => runApp(const MaterialApp(
    title: 'Turbo Sarak', debugShowCheckedModeBanner: false, home: Race()));

const finish = 3000.0; // metres

class Rival {
  Rival(this.z, this.x, this.speed, this.color);
  double z;
  final double x, speed;
  final Color color;
}

class Race extends StatefulWidget {
  const Race({super.key});
  @override
  State<Race> createState() => _RaceState();
}

class _RaceState extends State<Race> with SingleTickerProviderStateMixin {
  final rnd = Random();
  final rivals = <Rival>[];
  late final Ticker ticker;
  Duration last = Duration.zero;
  double pos = 0, x = 0, speed = 0, nitro = 1, time = 0;
  bool racing = false, done = false, left = false, right = false, boost = false;

  int get place => 1 + rivals.where((r) => r.z > pos).length;

  @override
  void initState() {
    super.initState();
    ticker = createTicker(tick)..start();
  }

  @override
  void dispose() {
    ticker.dispose();
    super.dispose();
  }

  void start() => setState(() {
        const colors = [Colors.blue, Colors.green, Colors.purple, Colors.orange, Colors.teal];
        rivals.clear();
        for (var i = 0; i < 9; i++) {
          rivals.add(Rival(15.0 + i * 22, const [-0.6, 0.0, 0.6][rnd.nextInt(3)],
              36.0 + rnd.nextInt(13), colors[i % 5]));
        }
        pos = x = speed = time = 0;
        nitro = 1;
        left = right = boost = done = false;
        racing = true;
      });

  void tick(Duration now) {
    final dt = min((now - last).inMicroseconds / 1e6, 0.05);
    last = now;
    if (!racing) return;
    setState(() {
      time += dt;
      final turbo = boost && nitro > 0;
      nitro = (nitro + (turbo ? -0.35 : 0.07) * dt).clamp(0.0, 1.0);
      final top = turbo ? 82.0 : 56.0;
      speed += (top - speed) * dt * (turbo ? 1.5 : 0.6);
      if (x.abs() > 1.0 && speed > 25) speed -= 45 * dt; // off the road
      final steer = (right ? 1.0 : 0.0) - (left ? 1.0 : 0.0);
      // curves push the car outwards
      x += (steer * 1.6 - World.curve(pos) * speed / 110) * dt;
      x = x.clamp(-1.4, 1.4);
      pos += speed * dt;
      for (final r in rivals) {
        r.z += r.speed * dt;
        final gap = r.z - pos;
        if (gap > -1 && gap < 3 && (r.x - x).abs() < 0.36) {
          speed *= 0.55;
          r.z = pos + 4;
        }
      }
      if (pos >= finish) {
        racing = false;
        done = true;
      }
    });
  }

  KeyEventResult onKey(FocusNode node, KeyEvent event) {
    final down = event is! KeyUpEvent;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowLeft) {
      left = down;
    } else if (key == LogicalKeyboardKey.arrowRight) {
      right = down;
    } else if (key == LogicalKeyboardKey.space) {
      boost = down;
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  Widget pad(IconData icon, Color color, void Function(bool) set) => Listener(
        onPointerDown: (_) => set(true),
        onPointerUp: (_) => set(false),
        onPointerCancel: (_) => set(false),
        child: Container(
          width: 74,
          height: 74,
          decoration: BoxDecoration(
              color: color.withAlpha(190),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3)),
          child: Icon(icon, color: Colors.white, size: 40),
        ),
      );

  Widget label(String text, double size) => Text(text,
      style: TextStyle(
          color: Colors.white,
          fontSize: size,
          fontStyle: FontStyle.italic,
          fontWeight: FontWeight.w900,
          shadows: const [Shadow(blurRadius: 10)]));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Focus(
        autofocus: true,
        onKeyEvent: onKey,
        child: Stack(fit: StackFit.expand, children: [
          CustomPaint(painter: World(rivals, pos, x, boost && nitro > 0)),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  label('POS $place/10', 24),
                  label('${(speed * 3.6).round()} km/h', 30),
                ]),
                const SizedBox(height: 8),
                LinearProgressIndicator(value: (pos / finish).clamp(0.0, 1.0), color: Colors.amber),
                const SizedBox(height: 6),
                LinearProgressIndicator(value: nitro, minHeight: 10, color: Colors.cyanAccent),
                const Spacer(),
                Row(children: [
                  pad(Icons.arrow_left, Colors.black, (v) => left = v),
                  const SizedBox(width: 14),
                  pad(Icons.arrow_right, Colors.black, (v) => right = v),
                  const Spacer(),
                  pad(Icons.local_fire_department, Colors.deepOrange, (v) => boost = v),
                ]),
              ]),
            ),
          ),
          if (!racing)
            Container(
              color: Colors.black54,
              alignment: Alignment.center,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                label(done ? (place == 1 ? 'YOU WIN!' : 'FINISH: $place/10') : 'TURBO SARAK', 42),
                const SizedBox(height: 10),
                label(done ? '${time.toStringAsFixed(1)} seconds' : 'Arrows: steer, Space: nitro', 18),
                const SizedBox(height: 26),
                FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: Colors.deepOrange,
                      padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 18)),
                  onPressed: start,
                  child: label(done ? 'RACE AGAIN' : 'START RACE', 22),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}

class World extends CustomPainter {
  World(this.rivals, this.pos, this.x, this.turbo);
  final List<Rival> rivals;
  final double pos, x;
  final bool turbo;

  static Paint bloom(Color color, double radius) => Paint()
    ..color = color
    ..blendMode = BlendMode.plus
    ..maskFilter = MaskFilter.blur(BlurStyle.normal, max(0.1, radius));

  static double curve(double z) => sin(z / 170) * 0.8 + sin(z / 67) * 0.35;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final horizon = h * 0.38, ground = h * 0.84;
    final half = min(w * 0.48, h * 0.6);
    double scale(double d) => 8 / (8 + max(d, -4.0));
    double yAt(double d) => horizon + (ground - horizon) * scale(d);
    double xAt(double d, double lane) {
      final bend = curve(pos) * pow(max(d, 0.0) / 45, 2);
      return w / 2 + (bend + lane - x * 0.8) * half * scale(d);
    }

    void quad(double near, double far, double a, double b, Color color) {
      canvas.drawPath(
          Path()
            ..addPolygon([
              Offset(xAt(near, a), yAt(near)),
              Offset(xAt(near, b), yAt(near)),
              Offset(xAt(far, b), yAt(far)),
              Offset(xAt(far, a), yAt(far)),
            ], true),
          Paint()..color = color);
    }

    // Sunset sky, sun and skyline
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.center,
              colors: [Color(0xFF1B1140), Color(0xFFD6457A), Color(0xFFFFA94D)])
              .createShader(Offset.zero & size));
    canvas.drawCircle(Offset(w * 0.5, horizon - h * 0.07), h * 0.08,
        Paint()..color = const Color(0xFFFFE08A));
    for (var i = -2; i < 18; i++) {
      final left = i * w / 14 - (curve(pos) * w * 0.08);
      final tall = h * (0.06 + (i * 53 % 13).abs() / 100);
      canvas.drawRect(Rect.fromLTWH(left, horizon - tall, w / 17, tall),
          Paint()..color = const Color(0xFF241B45));
      for (var y = horizon - tall + 8; y < horizon - 8; y += 14) {
        canvas.drawRect(Rect.fromLTWH(left + 8, y, 5, 5), Paint()..color = Colors.amberAccent);
      }
    }
    canvas.drawRect(Rect.fromLTRB(0, horizon, w, h), Paint()..color = const Color(0xFF14352B));

    // Road in short slices, far to near
    final offset = pos % 6;
    for (var i = 50; i >= -1; i--) {
      final near = i * 3.0 - offset, far = near + 3.05;
      if (far < -4) continue;
      final even = ((pos + near + 1) / 3).floor().isEven;
      quad(near, far, -5, 5, even ? const Color(0xFF17402F) : const Color(0xFF14352B));
      quad(near, far, -1.12, 1.12, even ? Colors.red : Colors.white);
      quad(near, far, -1.0, 1.0, even ? const Color(0xFF3A3A44) : const Color(0xFF34343D));
      if (even) {
        quad(near, far, -0.34, -0.31, Colors.white);
        quad(near, far, 0.31, 0.34, Colors.white);
      }
    }

    // Procedural instancing: a few shapes, copied endlessly along the street.
    // The seed comes from the position, so each building always looks the same.
    const walls = [Color(0xFF2F5F9E), Color(0xFFA34A32), Color(0xFF4A3D80), Color(0xFF8C6A4A)];
    final first = (pos / 8).floor();
    for (var n = first + 18; n >= first; n--) {
      final d = n * 8.0 - pos;
      if (d < 0) continue;
      for (final side in [-1, 1]) {
        final seed = Random(n * 2 + side);
        final s = scale(d);
        final width = half * (0.55 + seed.nextDouble() * 0.35) * s;
        final tall = half * (0.7 + seed.nextDouble() * 1.3) * s;
        final base = Offset(xAt(d, side * 2.2), yAt(d));
        final body = Rect.fromLTWH(base.dx - width / 2, base.dy - tall, width, tall);
        canvas.drawRect(body, Paint()..color = walls[seed.nextInt(walls.length)]);
        // Brick texture: mortar lines with staggered joints
        final mortar = Paint()
          ..color = Colors.black26
          ..strokeWidth = max(0.5, 2 * s);
        final brick = tall / 18;
        for (var row = 1; row < 18; row++) {
          final y = body.top + row * brick;
          canvas.drawLine(Offset(body.left, y), Offset(body.right, y), mortar);
          for (var k = row.isEven ? 1 : 0; k < 8; k += 2) {
            final bx = body.left + width * k / 8;
            canvas.drawLine(Offset(bx, y), Offset(bx, y + brick), mortar);
          }
        }
        final glass = Paint();
        final lit = Path();
        for (var row = 0; row < 6; row++) {
          for (var col = 0; col < 3; col++) {
            final on = seed.nextBool();
            glass.color = on ? const Color(0xFFFFD56B) : const Color(0xFF14182A);
            final window = Rect.fromLTWH(body.left + width * (0.12 + col * 0.29),
                body.top + tall * (0.08 + row * 0.14), width * 0.18, tall * 0.08);
            canvas.drawRect(window, glass);
            if (on) lit.addRect(window);
          }
        }
        // Emissive bloom: a soft blurred copy of the light on top
        canvas.drawPath(lit, bloom(const Color(0x99FFC14D), 10 * s));

        // Neon sign
        const words = ['CHAI', 'TIRODO', 'NITRO', 'DHABA'];
        const neon = [Color(0xFFFF2D95), Color(0xFF00E5FF), Color(0xFF76FF03), Color(0xFFFFEA00)];
        final pick = seed.nextInt(4);
        final sign = TextPainter(
            text: TextSpan(
                text: words[pick],
                style: TextStyle(
                    color: Colors.white,
                    fontSize: max(1.0, width * 0.2),
                    fontWeight: FontWeight.w900,
                    shadows: [
                      Shadow(color: neon[pick], blurRadius: 8 * s),
                      Shadow(color: neon[pick], blurRadius: 24 * s),
                    ])),
            textDirection: TextDirection.ltr)
          ..layout();
        final spot = Offset(base.dx - sign.width / 2, body.bottom - tall * 0.16);
        final frame = (spot & sign.size).inflate(3 * s);
        canvas.drawRect(frame, Paint()..color = const Color(0xDD0B0B14));
        canvas.drawRect(
            frame,
            Paint()
              ..color = neon[pick]
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2 * s);
        sign.paint(canvas, spot);
      }
    }

    // Street lights
    for (var d = 120 - pos % 20; d > 0; d -= 20) {
      for (final side in [-1.35, 1.35]) {
        final s = scale(d);
        final foot = Offset(xAt(d, side), yAt(d));
        final top = foot.translate(0, -half * 0.8 * s);
        canvas.drawLine(foot, top, Paint()
          ..color = Colors.black87
          ..strokeWidth = 8 * s);
        canvas.drawCircle(top, 28 * s, bloom(Colors.cyanAccent, 16 * s));
        canvas.drawCircle(top, 10 * s, Paint()..color = Colors.white);
      }
    }

    void car(double cx, double base, double width, Color color, bool fire) {
      final u = width / 100;
      Rect r(double l, double t, double rw, double rh) =>
          Rect.fromLTWH(cx + l * u, base + t * u, rw * u, rh * u);
      void box(Rect rect, Color c, double round) => canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(round * u)), Paint()..color = c);
      canvas.drawOval(r(-58, -10, 116, 18), Paint()..color = Colors.black45);
      box(r(-50, -20, 18, 22), Colors.black, 5);
      box(r(32, -20, 18, 22), Colors.black, 5);
      box(r(-30, -58, 60, 30), color, 14);
      box(r(-24, -53, 48, 18), const Color(0xFF12202F), 8);
      box(r(-50, -38, 100, 30), color, 10);
      // Glossy paint, then rust patches and scratches (same every frame)
      box(r(-44, -36, 88, 5), Colors.white24, 3);
      final wear = Random(color.hashCode);
      for (var i = 0; i < 14; i++) {
        final spot = Offset(cx + (wear.nextDouble() * 88 - 44) * u,
            base - (10 + wear.nextDouble() * 24) * u);
        canvas.drawCircle(spot, (0.8 + wear.nextDouble() * 2.2) * u,
            Paint()..color = i.isEven ? const Color(0xCC8D4A22) : const Color(0xAA5D2E12));
      }
      for (var i = 0; i < 7; i++) {
        final from = Offset(cx + (wear.nextDouble() * 80 - 42) * u,
            base - (12 + wear.nextDouble() * 20) * u);
        canvas.drawLine(
            from,
            from.translate((5 + wear.nextDouble() * 10) * u, (wear.nextDouble() * 6 - 3) * u),
            Paint()
              ..color = Colors.white60
              ..strokeWidth = 0.8 * u);
      }
      box(r(-52, -44, 104, 6), Colors.black87, 2); // spoiler
      box(r(-44, -28, 24, 8), Colors.redAccent, 3);
      box(r(20, -28, 24, 8), Colors.redAccent, 3);
      canvas.drawRect(r(-44, -28, 24, 8), bloom(Colors.redAccent, 7 * u));
      canvas.drawRect(r(20, -28, 24, 8), bloom(Colors.redAccent, 7 * u));
      box(r(-12, -18, 24, 9), Colors.white, 2);
      if (fire) {
        for (final p in [-28.0, 18.0]) {
          canvas.drawOval(r(p, -8, 10, 28), Paint()..color = Colors.cyanAccent);
        }
      }
    }

    final sorted = List.of(rivals)..sort((a, b) => b.z.compareTo(a.z));
    void drawRival(Rival r) {
      final d = r.z - pos;
      car(xAt(d, r.x), yAt(d), half * 0.42 * scale(d), r.color, false);
    }

    // Planar reflection: draw things again, upside down, only on the road
    final road = Path()
      ..addPolygon([
        for (var d = -3.0; d <= 147; d += 5) Offset(xAt(d, -1), yAt(d)),
        for (var d = 147.0; d >= -3; d -= 5) Offset(xAt(d, 1), yAt(d)),
      ], true);
    canvas.save();
    canvas.clipPath(road);
    // the wet road mirrors the sunset
    canvas.drawRect(
        Rect.fromLTRB(0, horizon, w, h),
        Paint()
          ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xAAFFA94D), Color(0x55D6457A), Color(0x221B1140)])
              .createShader(Rect.fromLTRB(0, horizon, w, h)));
    canvas.saveLayer(null, Paint()..color = const Color(0x70FFFFFF));
    for (var d = 120 - pos % 20; d > 0; d -= 20) {
      for (final side in [-1.05, 1.05]) {
        final s = scale(d);
        final foot = Offset(xAt(d, side), yAt(d));
        final low = foot.translate(0, half * 0.8 * s);
        canvas.drawLine(foot, low, Paint()
          ..color = Colors.cyanAccent
          ..strokeWidth = 5 * s);
        canvas.drawCircle(low, 12 * s, Paint()..color = Colors.cyanAccent);
      }
    }
    void mirror(double cx, double base, double width, Color color, bool fire) {
      canvas.save();
      canvas.translate(0, base * 2);
      canvas.scale(1, -1);
      car(cx, base, width, color, fire);
      canvas.restore();
    }

    for (final r in sorted.where((r) => r.z - pos > -4 && r.z - pos < 140)) {
      final d = r.z - pos;
      mirror(xAt(d, r.x), yAt(d), half * 0.42 * scale(d), r.color, false);
    }
    mirror(w / 2 + x * half * 0.2, ground, half * 0.42, const Color(0xFFE31B23), turbo);
    canvas.restore();
    canvas.restore();

    // Volumetric light: see-through cones that fade out, added on top
    void beam(Offset from, Offset left, Offset right, Color color) {
      final to = Offset.lerp(left, right, 0.5)!;
      if ((to - from).distance < 1) return;
      canvas.drawPath(
          Path()..addPolygon([from, left, right], true),
          Paint()
            ..blendMode = BlendMode.plus
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6)
            ..shader = RadialGradient(colors: [color, color.withAlpha(0)])
                .createShader(Rect.fromCircle(center: from, radius: (to - from).distance)));
    }

    // Street lamp beams falling onto the road
    for (var d = 120 - pos % 20; d > 0; d -= 20) {
      for (final side in [-1.35, 1.35]) {
        final lamp = Offset(xAt(d, side), yAt(d) - half * 0.8 * scale(d));
        final spread = half * 0.45 * scale(d);
        final floor = Offset(xAt(d, side * 0.7), yAt(d));
        beam(lamp, floor.translate(-spread, 0), floor.translate(spread, 0),
            const Color(0x7780F0FF));
      }
    }

    // Headlights shining ahead of your car
    for (final p in [-0.12, 0.12]) {
      final lane = x * 0.25 + p;
      final from = Offset(w / 2 + x * half * 0.2 + p * half, ground - half * 0.1);
      beam(from, Offset(xAt(22, lane - 0.4), yAt(22)), Offset(xAt(22, lane + 0.4), yAt(22)),
          const Color(0x99FFF3C4));
    }

    for (final r in sorted.where((r) => r.z - pos > 0 && r.z - pos < 140)) {
      drawRival(r);
    }
    car(w / 2 + x * half * 0.2, ground, half * 0.42, const Color(0xFFE31B23), turbo);
    for (final r in sorted.where((r) => r.z - pos <= 0 && r.z - pos > -4)) {
      drawRival(r);
    }

    if (turbo) {
      final streak = Paint()
        ..color = Colors.white38
        ..strokeWidth = 3;
      final center = Offset(w / 2, horizon);
      for (var i = 0; i < 24; i++) {
        final dir = Offset(cos(i * 0.7), sin(i * 0.7));
        final from = 0.45 + (pos / 25 + i * 0.37) % 0.4;
        canvas.drawLine(center + dir * (w * from), center + dir * (w * (from + 0.12)), streak);
      }
    }

    // Movie colour grade: orange highlights, teal shadows, dark corners
    final screen = Offset.zero & size;
    canvas.drawRect(
        screen,
        Paint()
          ..blendMode = BlendMode.softLight
          ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xCCFF8A3D), Color(0x33FF8A3D), Color(0xDD007C8A)])
              .createShader(screen));
    canvas.drawRect(
        screen,
        Paint()
          ..shader = const RadialGradient(
              radius: 0.9,
              colors: [Colors.transparent, Color(0x22000000), Color(0xBB000000)],
              stops: [0.45, 0.7, 1.0]).createShader(screen));
    // Cinema bars
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h * 0.04), Paint()..color = Colors.black);
    canvas.drawRect(Rect.fromLTWH(0, h * 0.96, w, h * 0.04), Paint()..color = Colors.black);
  }

  @override
  bool shouldRepaint(World oldDelegate) => true;
}
