import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.nextRoute = '/login'});
  final String nextRoute;
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  static const blue = Color(0xFF005BC8);
  Timer? _timer;
  final _pages = PageController();
  bool _showIntro = false;
  int _index = 0;
  static const _titles = ['Sewa Mobil Lebih Mudah', 'Pilih Layanan Sesukamu', 'Siap Memulai Perjalanan?'];
  static const _descriptions = [
    'Temukan mobil pilihanmu dan pesan dalam beberapa langkah.',
    'Dengan sopir atau lepas kunci, sesuaikan dengan kebutuhan perjalananmu.',
    'Tentukan tanggal sewa dan temukan mobil untuk tujuan berikutnya.',
  ];
  static const _icons = [Icons.phone_android_rounded, Icons.vpn_key_outlined, Icons.calendar_month_outlined];

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => _showIntro = true);
    });
  }
  @override
  void dispose() {
    _timer?.cancel();
    _pages.dispose();
    super.dispose();
  }
  void _finish() => context.go(widget.nextRoute);

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _showIntro ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _showIntro ? Colors.white : blue,
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          child: _showIntro ? _intro() : _splash(),
        ),
      ),
    );
  }

  Widget _splash() => SafeArea(
    key: const ValueKey('splash'),
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(width: 280, height: 150, child: CustomPaint(painter: _CarPainter())),
          const SizedBox(height: 36),
          const Text('NOV RENT', style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: 2)),
          const SizedBox(height: 8),
          const Text('Your Journey, Your Way.', style: TextStyle(color: Color(0xFFDCEAFF), fontSize: 13)),
        ]),
      ),
    ),
  );

  Widget _intro() => SafeArea(
    key: const ValueKey('intro'),
    child: Column(children: [
      Align(alignment: Alignment.centerRight, child: Padding(
        padding: const EdgeInsets.only(right: 20, top: 8),
        child: TextButton(onPressed: _finish, child: const Text('Lewati', style: TextStyle(color: blue, fontWeight: FontWeight.w600))),
      )),
      Expanded(child: PageView.builder(
        controller: _pages,
        itemCount: _titles.length,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (context, i) => LayoutBuilder(builder: (context, c) => SingleChildScrollView(
          child: ConstrainedBox(constraints: BoxConstraints(minHeight: c.maxHeight), child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              SizedBox(width: 250, height: 220, child: Stack(alignment: Alignment.center, children: [
                Container(width: 205, height: 205, decoration: const BoxDecoration(color: Color(0xFFEAF3FF), shape: BoxShape.circle)),
                Positioned(top: 18, child: Icon(_icons[i], size: 104, color: blue)),
                const Positioned(bottom: 15, left: 10, right: 10, child: SizedBox(height: 115, child: CustomPaint(painter: _CarPainter()))),
              ])),
              const SizedBox(height: 40),
              Text(_titles[i], textAlign: TextAlign.center, style: const TextStyle(fontSize: 25, height: 1.2, fontWeight: FontWeight.w800, color: Color(0xFF14243C))),
              const SizedBox(height: 12),
              Text(_descriptions[i], textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, height: 1.5, color: Color(0xFF687386))),
            ]),
          )),
        )),
      )),
      Padding(padding: const EdgeInsets.fromLTRB(28, 12, 28, 24), child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(_titles.length, (i) => AnimatedContainer(duration: const Duration(milliseconds: 200), margin: const EdgeInsets.symmetric(horizontal: 3), width: i == _index ? 22 : 7, height: 7, decoration: BoxDecoration(color: i == _index ? blue : const Color(0xFFD9E2ED), borderRadius: BorderRadius.circular(8))))),
        const SizedBox(height: 24),
        SizedBox(width: double.infinity, child: FilledButton(onPressed: () {
          if (_index == _titles.length - 1) { _finish(); } else { _pages.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut); }
        }, style: FilledButton.styleFrom(backgroundColor: blue, foregroundColor: Colors.white, minimumSize: const Size(0, 52), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))), child: Text(_index == _titles.length - 1 ? 'Mulai Sekarang' : 'Selanjutnya  →'))),
      ])),
    ]),
  );
}

class _CarPainter extends CustomPainter {
  const _CarPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    final scale = (size.width / 220 < size.height / 120) ? size.width / 220 : size.height / 120;
    canvas.translate((size.width - 220 * scale) / 2, (size.height - 120 * scale) / 2);
    canvas.scale(scale);
    final p = Paint()..isAntiAlias = true;
    canvas.drawOval(const Rect.fromLTWH(5, 98, 210, 12), p..color = const Color(0x330B2545));
    final body = Path()..moveTo(4, 65)..lineTo(30, 55)..lineTo(56, 29)..quadraticBezierTo(63, 23, 77, 23)..lineTo(125, 23)..quadraticBezierTo(140, 23, 152, 36)..lineTo(174, 55)..lineTo(201, 65)..quadraticBezierTo(215, 70, 215, 85)..lineTo(211, 95)..lineTo(4, 95)..close();
    canvas.drawPath(body, p..color = const Color(0xFFFFFFFF));
    canvas.drawPath(body, p..color = const Color(0xFFBBCDE0)..style = PaintingStyle.stroke..strokeWidth = 1.4);
    p.style = PaintingStyle.fill;
    final windows = Path()..moveTo(45, 55)..lineTo(66, 31)..lineTo(101, 31)..lineTo(101, 55)..close()..moveTo(110, 31)..lineTo(128, 31)..quadraticBezierTo(140, 33, 163, 55)..lineTo(110, 55)..close();
    canvas.drawPath(windows, p..color = const Color(0xFF182C46));
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(181, 66, 27, 10), const Radius.circular(4)), p..color = const Color(0xFFC1D9F2));
    for (final x in [45.0, 173.0]) {
      canvas.drawCircle(Offset(x, 94), 19, p..color = const Color(0xFF182C46));
      canvas.drawCircle(Offset(x, 94), 10, p..color = const Color(0xFFBFCAD7));
      canvas.drawCircle(Offset(x, 94), 5, p..color = const Color(0xFFE9EFF6));
    }
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant _CarPainter oldDelegate) => false;
}
