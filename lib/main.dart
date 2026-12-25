import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

void main() => runApp(
    const MaterialApp(debugShowCheckedModeBanner: false, home: Game()));

// Change these if controls are mirrored or a character faces the wrong way.
const double side = -1; // 1 or -1
const double girlTurn = -pi / 2, policeTurn = 0, dogTurn = 0;

class Item {
  Item(this.node, this.lane, this.z, this.train);
  final Node node;
  final int lane;
  double z;
  final bool train;
}

class Prop {
  Prop(this.node, this.x, this.y, this.z);
  final Node node;
  final double x, y, z;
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
  final props = <Prop>[];
  static const span = 98.0; // scenery repeats after this distance
  late final Ticker ticker;
  late final Node girl, police, dog, train, bench, building;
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
    bench = await model('bench', 0);
    building = await model('building', 0);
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
    scenery();
    scene.add(girl);
    scene.add(police);
    scene.add(dog);
    place();
    ticker.start();
    setState(() => ready = true);
  }

  void prop(Node node, double x, double y, double z) {
    props.add(Prop(node, x, y, z));
    scene.add(node);
  }

  void scenery() {
    final grass = vm.Vector4(0.25, 0.55, 0.2, 1);
    final stone = vm.Vector4(0.7, 0.68, 0.62, 1);
    final yellow = vm.Vector4(0.95, 0.75, 0.1, 1);
    final leaf = vm.Vector4(0.13, 0.42, 0.16, 1);
    final light = vm.Vector4(0.2, 0.52, 0.18, 1);
    final wood = vm.Vector4(0.36, 0.22, 0.12, 1);
    final bin = vm.Vector4(0.1, 0.35, 0.4, 1);
    final dark = vm.Vector4(0.12, 0.13, 0.16, 1);

    for (final s in [-1.0, 1.0]) {
      // Platform, yellow edge and grass stay still
      scene.add(box(2.4, 0.5, 140, stone)..position = vm.Vector3(s * 5.0, 0.1, 55));
      scene.add(box(0.2, 0.52, 140, yellow)..position = vm.Vector3(s * 3.85, 0.11, 55));
      scene.add(box(30, 0.1, 140, grass)..position = vm.Vector3(s * 21.0, -0.2, 55));

      for (var i = 0; i < 7; i++) {
        final z = i * 14.0;

        final tree = Node()
          ..add(box(0.35, 1.8, 0.35, wood)..position = vm.Vector3(0, 0.9, 0))
          ..add(box(1.8, 1.2, 1.8, leaf)..position = vm.Vector3(0, 2.3, 0))
          ..add(box(1.3, 1.1, 1.3, light)
            ..position = vm.Vector3(0, 3.2, 0)
            ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), pi / 4));
        prop(tree, s * 7.4, 0, z);

        final house = Node()..add(building.clone());
        final tall = 0.8 + rnd.nextInt(6) * 0.12;
        house.scale = vm.Vector3(1, tall, 1);
        prop(house, s * 12.5, 0, z + 5);

        final seat = Node()..add(bench.clone());
        seat.rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), s * pi / 2);
        prop(seat, s * 5.4, 0.35, z + 7);

        final trash = Node()
          ..add(box(0.55, 0.8, 0.55, bin)..position = vm.Vector3(0, 0.4, 0))
          ..add(box(0.65, 0.12, 0.65, dark)..position = vm.Vector3(0, 0.86, 0));
        prop(trash, s * 4.5, 0.35, z + 10);

        final lamp = Node()
          ..add(box(0.14, 3.4, 0.14, dark)..position = vm.Vector3(0, 1.7, 0))
          ..add(box(0.7, 0.25, 0.4, yellow)..position = vm.Vector3(-s * 0.25, 3.4, 0));
        prop(lamp, s * 6.0, 0.35, z + 2);
      }
    }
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
    final bounce = sin(distance * 2.2).abs();
    police.position = vm.Vector3(x * side - 0.9, bounce * 0.2, -1.8);
    dog.position = vm.Vector3(x * side + 0.9, (1 - bounce) * 0.3, -1.4);
    for (final p in props) {
      p.node.position = vm.Vector3(p.x, p.y, (p.z - distance) % span - 8);
    }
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
          ? (Node()
            ..add(train.clone())
            ..scale = vm.Vector3(1.5, 1.6, 1))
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
        if (isCoin) {
          i.node.rotation =
              vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), distance);
        }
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
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: (_) {
          drag = Offset.zero;
          swiped = false;
        },
        onPanUpdate: onSwipe,
        child: Stack(fit: StackFit.expand, children: [
          const DecoratedBox(
              decoration: BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.center,
                      colors: [Color(0xFF3F7FD0), Color(0xFFCDEBFF)]))),
          for (final c in const [(-0.7, -0.8), (0.1, -0.65), (0.75, -0.85)])
            Align(
                alignment: Alignment(c.$1, c.$2),
                child: const Icon(Icons.cloud, size: 110, color: Colors.white70)),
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
