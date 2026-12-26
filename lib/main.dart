import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:sensors_plus/sensors_plus.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final cameras = await availableCameras();
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    home: MagicPage(camera: cameras.isEmpty ? null : cameras.first),
  ));
}

enum Stage { idle, circle, stickman, card, gone }

class MagicPage extends StatefulWidget {
  final CameraDescription? camera;
  const MagicPage({super.key, required this.camera});
  @override
  State<MagicPage> createState() => _MagicPageState();
}

class _MagicPageState extends State<MagicPage>
    with SingleTickerProviderStateMixin {
  CameraController? _cam;
  Stage stage = Stage.idle;
  Offset cardPos = Offset.zero;
  Offset cardVel = Offset.zero;
  StreamSubscription? _sub;
  late AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900))
      ..addListener(() => setState(() {}));
    if (widget.camera != null) {
      _cam = CameraController(widget.camera!, ResolutionPreset.high,
          enableAudio: false);
      _cam!.initialize().then((_) {
        if (mounted) setState(() {});
      });
    }
    _sub = accelerometerEventStream().listen((e) {
      if (stage == Stage.card) {
        cardVel += Offset(-e.x * 0.6, e.y * 0.6);
        cardVel *= 0.92;
        cardPos += cardVel;
        cardPos = Offset(
          cardPos.dx.clamp(-140.0, 140.0),
          cardPos.dy.clamp(-180.0, 220.0),
        );
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _cam?.dispose();
    _sub?.cancel();
    _anim.dispose();
    super.dispose();
  }

  void _tap() {
    if (stage == Stage.idle) {
      setState(() => stage = Stage.circle);
      _anim.forward(from: 0);
      Timer(const Duration(milliseconds: 900), () {
        if (mounted) setState(() => stage = Stage.stickman);
        _anim.forward(from: 0);
        Timer(const Duration(milliseconds: 1600), () {
          if (mounted) {
            setState(() {
              stage = Stage.card;
              cardPos = const Offset(0, 90);
            });
          }
        });
      });
    }
  }

  void _reset() => setState(() {
        stage = Stage.idle;
        cardPos = Offset.zero;
        cardVel = Offset.zero;
      });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final center = Offset(size.width / 2, size.height * 0.42);
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: _tap,
        onLongPress: _reset,
        onPanUpdate: (d) {
          if (stage == Stage.card) {
            setState(() => cardPos += d.delta);
          }
        },
        onPanEnd: (d) {
          if (stage == Stage.card &&
              d.velocity.pixelsPerSecond.distance > 900) {
            setState(() => stage = Stage.gone);
          }
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_cam != null && _cam!.value.isInitialized)
              CameraPreview(_cam!)
            else
              const ColoredBox(color: Color(0xFF1A1A2E)),
            if (stage != Stage.idle)
              Positioned(
                left: center.dx - 55,
                top: center.dy - 55,
                child: Container(
                  width: 110,
                  height: 110,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.red.withOpacity(0.85),
                    boxShadow: const [
                      BoxShadow(color: Colors.redAccent, blurRadius: 30)
                    ],
                  ),
                ),
              ),
            if (stage == Stage.stickman || stage == Stage.card)
              Positioned(
                left: center.dx + 70,
                top: center.dy - 90,
                child: CustomPaint(
                  size: const Size(70, 110),
                  painter: StickManPainter(_anim.value),
                ),
              ),
            if (stage == Stage.stickman)
              Positioned(
                left: center.dx + 110,
                top: center.dy - 130,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12)),
                  child: const Text('أبراكادابرا!',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            if (stage == Stage.card)
              Positioned(
                left: center.dx - 35 + cardPos.dx,
                top: center.dy - 50 + cardPos.dy,
                child: Transform.rotate(
                  angle: cardVel.dx * 0.004,
                  child: Container(
                    width: 70,
                    height: 100,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red, width: 3),
                    ),
                    child: const Center(
                      child: Text('🂡',
                          style: TextStyle(fontSize: 44, color: Colors.red)),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class StickManPainter extends CustomPainter {
  final double t;
  StickManPainter(this.t);
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.black
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    final wave = sin(t * pi * 4) * 14;
    canvas.drawCircle(const Offset(35, 16), 13, p..style = PaintingStyle.stroke);
    canvas.drawLine(const Offset(35, 29), const Offset(35, 66), p);
    canvas.drawLine(const Offset(35, 42), Offset(12, 58), p);
    canvas.drawLine(const Offset(35, 42), Offset(58, 30 + wave), p);
    canvas.drawLine(Offset(58, 30 + wave), Offset(68, 14 + wave),
        p..color = Colors.amber);
    canvas.drawLine(const Offset(35, 66), const Offset(18, 100), p);
    canvas.drawLine(const Offset(35, 66), const Offset(52, 100), p);
  }

  @override
  bool shouldRepaint(covariant StickManPainter old) => old.t != t;
}
