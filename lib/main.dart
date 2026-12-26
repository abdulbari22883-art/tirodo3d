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
  Prop(this.node, this.x, this.y, this.z, this.back);
  final Node node;
  final double x, y, z, back;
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
  final models = <String, Node>{};
  final props = <Prop>[];
  static const span = 98.0; // scenery repeats after this distance
  late final Ticker ticker;
  late final Node girl, police, dog;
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

  final meshes = <String, Mesh>{};

  Node box(double w, double h, double d, vm.Vector4 color) => Node(
      mesh: meshes.putIfAbsent(
          '$w $h $d $color',
          () => Mesh(CuboidGeometry(vm.Vector3(w, h, d)),
              UnlitMaterial()..baseColorFactor = color)));

  vm.Vector4 rgb(int hex) => vm.Vector4(((hex >> 16) & 255) / 255,
      ((hex >> 8) & 255) / 255, (hex & 255) / 255, 1);

  // A flat round disc made from turned squares
  Node coin() {
    final gold = rgb(0xFFB300);
    final node = Node();
    for (var i = 0; i < 4; i++) {
      node.add(box(0.5, 0.5, 0.1 + i * 0.002, gold)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), i * pi / 8));
    }
    return node;
  }

  Node barrier() {
    final node = Node()
      ..add(box(1.8, 0.8, 0.2, rgb(0xEEEEEE))..position = vm.Vector3(0, 0.3, 0));
    for (var i = -1; i <= 1; i++) {
      node.add(box(0.24, 0.92, 0.22, rgb(0xC62828))
        ..position = vm.Vector3(i * 0.55, 0.3, 0)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -pi / 6));
    }
    for (final p in [-0.75, 0.75]) {
      node.add(box(0.14, 0.5, 0.14, rgb(0x15151C))..position = vm.Vector3(p, -0.2, 0));
    }
    return node;
  }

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
    for (final name in [
      'sky', 'track', 'tile', 'road', 'grass', 'ocean', 'city', 'building',
      'bench', 'train', 'train_orange', 'train_yellow', 'train_white'
    ]) {
      models[name] = await model(name, 0);
    }
    scene.add(box(9, 0.1, 140, vm.Vector4(0.12, 0.11, 0.1, 1))
      ..position = vm.Vector3(0, -0.15, 55));
    scenery();
    scene.add(girl);
    scene.add(police);
    scene.add(dog);
    place();
    ticker.start();
    setState(() => ready = true);
  }

  Node copy(String name, [double turn = 0]) {
    final node = Node()..add(models[name]!.clone());
    node.rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), turn);
    return node;
  }

  void prop(Node node, double x, double y, double z, [double back = 8]) {
    props.add(Prop(node, x, y, z, back));
    scene.add(node);
  }

  void scenery() {
    final pole = rgb(0x1A1C24);
    scene.add(copy('sky')..position = vm.Vector3(0, 0, 30));
    scene.add(box(90, 0.1, 160, rgb(0x2B2B30))..position = vm.Vector3(0, -0.7, 55));

    for (var i = 0; i < 20; i++) {
      final z = i * 4.9;
      for (final x in [-2.2, 0.0, 2.2]) {
        prop(copy('track'), x, -0.06, z, 10);
      }
      prop(copy('tile'), -5.0, 0.3, z, 10);
      prop(copy('tile'), 5.0, 0.3, z, 10);
    }

    for (var i = 0; i < 10; i++) {
      for (final s in [-1.0, 1.0]) {
        prop(copy('road'), s * 8.6, -0.02, i * 9.8 + 2, 12);
        prop(copy('grass', i * 0.7), s * (i.isOdd ? 6.8 : 11.4), -0.1,
            i * 9.8 + (s + 1) * 2, 10);
      }
      prop(copy('ocean'), -15, -0.35, i * 9.8, 12);
    }

    for (final s in [-1.0, 1.0]) {
      for (var i = 0; i < 7; i++) {
        prop(copy('bench', -s * pi / 2), s * 5.4, 0.32, i * 14.0 + 3);
        final lamp = Node()
          ..add(box(0.12, 3.6, 0.12, pole)..position = vm.Vector3(0, 1.8, 0))
          ..add(box(0.45, 0.22, 0.35, rgb(0xFFF3B0))..position = vm.Vector3(-s * 0.3, 3.6, 0));
        prop(lamp, s * 6.0, 0.3, i * 14.0 + 10);
      }
      for (var i = 0; i < 2; i++) {
        prop(copy('city'), s > 0 ? 24 : -32, -0.2, i * 49.0, 35);
      }
      for (var i = 0; i < 3; i++) {
        prop(copy('building'), s > 0 ? 13 : -21.5, 0, i * 32.66 + 9, 10);
      }
    }

    for (var i = 0; i < 5; i++) {
      final gate = Node()
        ..add(box(8.4, 0.3, 0.3, pole)..position = vm.Vector3(0, 5.0, 0))
        ..add(box(8.4, 0.1, 0.1, pole)..position = vm.Vector3(0, 4.3, 0));
      for (final p in [-4.1, 4.1]) {
        gate.add(box(0.25, 5.0, 0.25, pole)..position = vm.Vector3(p, 2.5, 0));
      }
      for (var l = -1; l <= 1; l++) {
        gate
          ..add(box(0.4, 0.8, 0.2, pole)..position = vm.Vector3(l * 2.2, 4.3, -0.1))
          ..add(box(0.2, 0.2, 0.05, rgb(0x2EE66B))..position = vm.Vector3(l * 2.2, 4.5, -0.23))
          ..add(box(0.2, 0.2, 0.05, rgb(0xE53935))..position = vm.Vector3(l * 2.2, 4.15, -0.23));
      }
      prop(gate, 0, 0, i * 19.6 + 12);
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
    police.position = vm.Vector3(x * side - 1.0, bounce * 0.2, -2.6);
    dog.position = vm.Vector3(x * side + 1.0, (1 - bounce) * 0.3, -2.2);
    for (final p in props) {
      p.node.position = vm.Vector3(p.x, p.y, (p.z - distance) % span - p.back + 2);
    }
  }

  void spawn() {
    final lanes = [-1, 0, 1]..shuffle(rnd);
    final blocked = 1 + rnd.nextInt(2);
    for (var n = 0; n < blocked; n++) {
      final isTrain = rnd.nextBool();
      final node = isTrain
          ? copy(const [
              'train', 'train_orange', 'train_yellow', 'train_white'
            ][rnd.nextInt(4)])
          : barrier();
      items.add(Item(node, lanes[n], 60, isTrain));
      scene.add(node);
    }
    for (var c = 0; c < 5; c++) {
      final node = coin();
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
          SceneView(scene,
              camera: PerspectiveCamera(
                  position: vm.Vector3(0, 4.2, -7),
                  target: vm.Vector3(0, 1.6, 8))),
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
