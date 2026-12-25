import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

void main() => runApp(
    const MaterialApp(debugShowCheckedModeBanner: false, home: Game()));

// Change these if controls are mirrored or a character faces the wrong way.
const double side = -1; // 1 or -1
const double girlTurn = pi / 2, policeTurn = 0, dogTurn = 0; // try pi or -pi / 2

class Item {
  Item(this.node, this.lane, this.z, this.train);
  final Node node;
  final int lane;
  double z;
  final bool train;
}

class Game extends StatefulWidget {
  const Game({super.key});
  @override
  State<Game> createState() => _GameState();
}

class _GameState extends State<Game> with SingleTickerProviderStateMixin {
  final scene = Scene();
  final rnd = Random();
  final items = <Item>[], coins = <Item>[];
  final sleepers = <Node>[];
  late final Ticker ticker;
  late final Node girl, police, dog, train;
  Duration last = Duration.zero;
  bool ready = false, playing = false;
  String? error;
  int lane = 0, coinCount = 0;
  double x = 0, jumpTime = -1, distance = 0, next = 0;
  Offset drag = Offset.zero;
  bool swiped = false;

  @override
  void initState() {
    super.initState();
    ticker = createTicker(tick);
    load().catchError((Object e) => setState(() => error = '$e'));
  }

  @override
  void dispose() {
    ticker.dispose();
    super.dispose();
  }

  Node box(double w, double h, double d, vm.Vector4 color) => Node(
      mesh: Mesh(CuboidGeometry(vm.Vector3(w, h, d)),
          UnlitMaterial()..baseColorFactor = color));

  Future<Node> model(String name, double turn) async {
    final inner = await Node.fromGlbAsset('assets/$name.glb');
    final holder = Node()..add(inner);
    holder.rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), turn);
    for (final a in inner.parsedAnimations) {
      inner.createAnimationClip(a)
        ..loop = true
        ..play();
    }
    return holder;
  }

  Future<void> load() async {
    await Scene.initializeStaticResources();
    girl = await model('girl', girlTurn);
    police = await model('police', policeTurn);
    dog = await model('dog', dogTurn);
    train = await model('train', 0);
    scene.add(box(9, 0.1, 140, vm.Vector4(0.12, 0.11, 0.1, 1))
      ..position = vm.Vector3(0, -0.15, 55));
    for (var l = -1; l <= 1; l++) {
      for (final r in [-0.55, 0.55]) {
        scene.add(box(0.1, 0.1, 140, vm.Vector4(0.6, 0.65, 0.7, 1))
          ..position = vm.Vector3(l * 2.2 + r, 0, 55));
      }
    }
    for (var i = 0; i < 40; i++) {
      final s = box(7.4, 0.05, 0.35, vm.Vector4(0.25, 0.13, 0.07, 1));
      sleepers.add(s);
      scene.add(s);
    }
    scene.add(girl);
    scene.add(police);
    scene.add(dog);
    place();
    ticker.start();
    setState(() => ready = true);
  }

  void start() => setState(() {
        for (final i in [...items, ...coins]) {
          scene.remove(i.node);
        }
        items.clear();
        coins.clear();
        lane = 0;
        coinCount = 0;
        x = distance = 0;
        next = 0;
        jumpTime = -1;
        playing = true;
      });

  void place() {
    final up = jumpTime < 0 ? 0.0 : sin(pi * jumpTime / 0.7) * 2;
    girl.position = vm.Vector3(x * side, up, 0);
    police.position = vm.Vector3(x * side - 0.7, 0, -2.2);
    dog.position = vm.Vector3(x * side + 0.8, 0, -1.8);
    for (var i = 0; i < sleepers.length; i++) {
      sleepers[i].position = vm.Vector3(0, -0.05, i * 2.0 - distance % 2 - 8);
    }
  }

  void spawn() {
    final lanes = [-1, 0, 1]..shuffle(rnd);
    final blocked = 1 + rnd.nextInt(2);
    for (var n = 0; n < blocked; n++) {
      final isTrain = rnd.nextBool();
      final node = isTrain
          ? (Node()..add(train.clone()))
          : box(1.6, 0.8, 0.3, vm.Vector4(0.9, 0.1, 0.1, 1));
      items.add(Item(node, lanes[n], 60, isTrain));
      scene.add(node);
    }
    for (var c = 0; c < 5; c++) {
      final node = box(0.45, 0.45, 0.1, vm.Vector4(1, 0.7, 0, 1));
      coins.add(Item(node, lanes[2], 60 + c * 2, false));
      scene.add(node);
    }
  }

  void tick(Duration now) {
    final dt = min((now - last).inMicroseconds / 1e6, 0.05);
    last = now;
    if (!playing) return;
    setState(() {
      final step = min(14 + distance / 60, 24.0) * dt;
      distance += step;
      next -= step;
      if (next <= 0) {
        spawn();
        next = 18;
      }
      x += (lane * 2.2 - x) * min(1.0, dt * 14);
      if (jumpTime >= 0) {
        jumpTime += dt;
        if (jumpTime > 0.7) jumpTime = -1;
      }
      place();
      final current = (x / 2.2).round();
      for (final i in [...items, ...coins]) {
        i.z -= step;
        final isCoin = coins.contains(i);
        i.node.position = vm.Vector3(
            i.lane * 2.2 * side, isCoin ? 0.8 : (i.train ? 0 : 0.4), i.z);
        final half = i.train ? 4.0 : 0.4;
        final hit = i.lane == current && i.z.abs() < half;
        if (hit && isCoin) {
          coinCount++;
        } else if (hit && (i.train || jumpTime < 0.1 || jumpTime > 0.6)) {
          playing = false;
        }
        if ((hit && isCoin) || i.z < -12) {
          scene.remove(i.node);
          items.remove(i);
          coins.remove(i);
        }
      }
    });
  }

  void onSwipe(DragUpdateDetails d) {
    drag += d.delta;
    if (swiped || !playing || drag.distance < 24) return;
    swiped = true;
    if (drag.dx.abs() > drag.dy.abs()) {
      lane = (lane + drag.dx.sign.toInt()).clamp(-1, 1);
    } else if (drag.dy < 0 && jumpTime < 0) {
      jumpTime = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
        fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white);
    if (!ready) {
      return Scaffold(
          backgroundColor: Colors.black,
          body: Center(child: Text(error ?? 'Loading...', style: style)));
    }
    return Scaffold(
      backgroundColor: const Color(0xFF7EB6E8),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: (_) {
          drag = Offset.zero;
          swiped = false;
        },
        onPanUpdate: onSwipe,
        child: Stack(fit: StackFit.expand, children: [
          SceneView(scene,
              camera: PerspectiveCamera(
                  position: vm.Vector3(0, 4.5, -7),
                  target: vm.Vector3(0, 1, 6))),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                  'Score ${distance.floor() + coinCount * 10}   Coins $coinCount',
                  style: style),
            ),
          ),
          if (!playing)
            Center(
              child: FilledButton(
                  onPressed: start,
                  child: const Text('Play Tirodo', style: style)),
            ),
        ]),
      ),
    );
  }
}
