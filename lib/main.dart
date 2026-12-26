import 'dart:async';
import 'package:flutter/material.dart';

void main() => runApp(MaterialApp(
    title: 'Tap Speed Test',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(brightness: Brightness.dark, colorSchemeSeed: Colors.deepPurple),
    home: const TapTest()));

class TapTest extends StatefulWidget {
  const TapTest({super.key});
  @override
  State<TapTest> createState() => _TapTestState();
}

class _TapTestState extends State<TapTest> {
  Timer? timer;
  final watch = Stopwatch();
  final best = <int, int>{}; // seconds -> best taps
  int seconds = 10, taps = 0;
  bool running = false, finished = false, pressed = false;

  double get left {
    if (finished) return 0;
    return (seconds - watch.elapsedMilliseconds / 1000).clamp(0.0, seconds.toDouble());
  }

  double get perSecond => taps / seconds;

  String get rank {
    if (perSecond >= 9) return 'Rocket! 🚀';
    if (perSecond >= 7) return 'Cheetah 🐆';
    if (perSecond >= 5) return 'Khargosh 🐇';
    return 'Kachwa 🐢';
  }

  void tap() {
    if (finished) return;
    if (!running) {
      running = true;
      watch
        ..reset()
        ..start();
      timer = Timer.periodic(const Duration(milliseconds: 50), (_) {
        if (watch.elapsedMilliseconds >= seconds * 1000) {
          finish();
        } else {
          setState(() {});
        }
      });
    }
    setState(() => taps++);
  }

  void finish() {
    timer?.cancel();
    watch.stop();
    setState(() {
      running = false;
      finished = true;
      pressed = false;
      if (taps > (best[seconds] ?? 0)) best[seconds] = taps;
    });
  }

  void reset([int? duration]) {
    timer?.cancel();
    watch
      ..stop()
      ..reset();
    setState(() {
      seconds = duration ?? seconds;
      taps = 0;
      running = false;
      finished = false;
      pressed = false;
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Widget stat(String name, String value) => Column(children: [
        Text(value, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900)),
        Text(name, style: const TextStyle(color: Colors.white70)),
      ]);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF1A1040), Color(0xFF4A1C6F)])),
        child: SafeArea(
          child: Column(children: [
            const SizedBox(height: 20),
            const Text('TAP SPEED TEST',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 3)),
            const SizedBox(height: 16),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 5, label: Text('5 sec')),
                ButtonSegment(value: 10, label: Text('10 sec')),
                ButtonSegment(value: 30, label: Text('30 sec')),
              ],
              selected: {seconds},
              onSelectionChanged: running ? null : (v) => reset(v.first),
            ),
            const SizedBox(height: 24),
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              stat('Time', left.toStringAsFixed(1)),
              stat('Taps', '$taps'),
              stat('Best', '${best[seconds] ?? 0}'),
            ]),
            Expanded(
              child: Center(
                child: finished
                    ? Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(rank,
                            style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w900)),
                        const SizedBox(height: 10),
                        Text('${perSecond.toStringAsFixed(1)} taps per second',
                            style: const TextStyle(fontSize: 20)),
                        const SizedBox(height: 28),
                        FilledButton.icon(
                            onPressed: reset,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Dobara')),
                      ])
                    : GestureDetector(
                        onTapDown: (_) {
                          pressed = true;
                          tap();
                        },
                        onTapUp: (_) => setState(() => pressed = false),
                        onTapCancel: () => setState(() => pressed = false),
                        child: SizedBox.square(
                          dimension: 260,
                          child: Stack(alignment: Alignment.center, children: [
                            SizedBox.expand(
                              child: CircularProgressIndicator(
                                  value: left / seconds,
                                  strokeWidth: 12,
                                  color: Colors.amber,
                                  backgroundColor: Colors.white12),
                            ),
                            AnimatedScale(
                              scale: pressed ? 0.9 : 1,
                              duration: const Duration(milliseconds: 60),
                              child: Container(
                                width: 220,
                                height: 220,
                                alignment: Alignment.center,
                                decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: LinearGradient(
                                        colors: [Color(0xFFFF5F6D), Color(0xFFFFB347)]),
                                    boxShadow: [
                                      BoxShadow(color: Color(0x88FF5F6D), blurRadius: 30)
                                    ]),
                                child: Text(running ? 'TAP!' : 'TAP TO\nSTART',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                        fontSize: 34,
                                        fontWeight: FontWeight.w900,
                                        color: Colors.white)),
                              ),
                            ),
                          ]),
                        ),
                      ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
