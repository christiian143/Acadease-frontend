import 'dart:async';
import 'package:flutter/material.dart';
import '../services/api_service.dart';

class ServerConnectionScreen extends StatefulWidget {
  final Widget child;
  final bool isAdmin;
  const ServerConnectionScreen({super.key, required this.child, this.isAdmin = false});

  @override
  State<ServerConnectionScreen> createState() => _ServerConnectionScreenState();
}

class _ServerConnectionScreenState extends State<ServerConnectionScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation;
  Timer? _timer;
  final Stopwatch _clock = Stopwatch();
  bool _ready = false;
  bool _failed = false;
  bool _checking = false;
  int _seconds = 0;

  @override
  void initState() {
    super.initState();
    _animation = AnimationController(vsync: this,
        duration: const Duration(milliseconds: 2700))..repeat();
    _connect();
  }

  Future<void> _connect() async {
    if (_checking || !mounted) return;
    setState(() {
      _checking = true;
      _failed = false;
      _seconds = 0;
    });
    _clock..reset()..start();
    _animation.repeat();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _seconds = _clock.elapsed.inSeconds);
    });
    const limit = Duration(seconds: 90);
    while (mounted && _clock.elapsed < limit) {
      bool online = false;
      try {
        online = await ApiService.checkServerConnection()
            .timeout(limit - _clock.elapsed);
      } catch (_) {
        online = false;
      }
      if (!mounted) return;
      if (online) {
        _timer?.cancel();
        _clock.stop();
        _animation.stop();
        setState(() { _ready = true; _checking = false; });
        return;
      }
      final remaining = limit - _clock.elapsed;
      if (remaining <= Duration.zero) break;
      await Future<void>.delayed(remaining < const Duration(seconds: 2)
          ? remaining : const Duration(seconds: 2));
    }
    if (!mounted) return;
    _timer?.cancel();
    _clock.stop();
    _animation.stop();
    setState(() { _failed = true; _checking = false; });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _clock.stop();
    _animation.dispose();
    super.dispose();
  }

  String get _message {
    if (_failed) return 'Unable to connect to the server.';
    if (_seconds >= 60) return 'Taking a little longer than usual...';
    if (_seconds >= 30) return 'Waiting for the server to respond...';
    return 'Connecting to server...';
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final admin = widget.isAdmin;
    final ink = admin ? (dark ? const Color(0xFFF1F5F3) : const Color(0xFF142B22)) : dark ? const Color(0xFFF1F5F9) : const Color(0xFF192B4A);
    final muted = admin ? (dark ? const Color(0xFF9BACBA) : const Color(0xFF64786E)) : dark ? const Color(0xFF94A3B8) : const Color(0xFF687A99);
    final blue = admin ? (dark ? const Color(0xFF30D3A0) : const Color(0xFF087F61)) : dark ? const Color(0xFF93C5FD) : const Color(0xFF2857D9);
    final pale = admin ? (dark ? const Color(0xFF344D4C) : const Color(0xFFD7E5DD)) : dark ? const Color(0xFF334155) : const Color(0xFFDCE7FC);
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return AnimatedSwitcher(
      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 350),
      child: _ready ? KeyedSubtree(key: const ValueKey('ready'), child: widget.child)
          : Scaffold(
        key: const ValueKey('connecting'),
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(gradient: LinearGradient(
            begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: admin ? (dark ? const [Color(0xFF07140F), Color(0xFF17382B)] : const [Colors.white, Color(0xFFE8F3ED)]) : dark ? const [Color(0xFF0F172A), Color(0xFF172B49)]
                : const [Colors.white, Color(0xFFEDF3FF)],
          )),
          child: SafeArea(child: LayoutBuilder(builder: (context, constraints) {
            return SingleChildScrollView(child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: constraints.maxWidth,
                minHeight: constraints.maxHeight,
              ),
              child: Padding(padding: const EdgeInsets.all(24), child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedBuilder(animation: _animation, builder: (context, _) {
                    final t = reduceMotion ? 0.0 : _animation.value;
                    return Transform.translate(offset: Offset(0, -6 * (1 - (2*t-1).abs())),
                      child: SizedBox(width: 86, height: 94, child: Stack(
                        clipBehavior: Clip.none, children: [
                        Positioned.fill(child: Container(
                          decoration: BoxDecoration(color: dark ? (admin ? const Color(0xFF12221C) : const Color(0xFF1E293B)) : Colors.white,
                              borderRadius: BorderRadius.circular(14), border: Border.all(color: blue, width: 2)),
                          child: Column(children: [
                            Container(height: 23, decoration: BoxDecoration(color: blue,
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(11)))),
                            Expanded(child: Padding(padding: const EdgeInsets.all(11), child: GridView.count(
                              padding: EdgeInsets.zero, physics: const NeverScrollableScrollPhysics(),
                              crossAxisCount: 3, crossAxisSpacing: 7, mainAxisSpacing: 6,
                              childAspectRatio: 1.35,
                              children: List.generate(9, (i) => Container(decoration: BoxDecoration(
                                  color: i == (t * 9).floor() % 9 ? blue : pale,
                                  borderRadius: BorderRadius.circular(3)))),
                            ))),
                          ]),
                        )),
                        for (final left in [19.0, 61.0]) Positioned(top: -6, left: left,
                            child: Container(width: 6, height: 15, decoration: BoxDecoration(
                                color: admin ? const Color(0xFF65C8A6) : const Color(0xFF83AAFF), borderRadius: BorderRadius.circular(4)))),
                      ],
                      )),
                    );
                  }),
                  const SizedBox(height: 24),
                  Text('Acadease', style: TextStyle(color: ink, fontSize: 32,
                      fontWeight: FontWeight.w800, letterSpacing: -1.2)),
                  const SizedBox(height: 4),
                  Text('Your campus, simplified.', style: TextStyle(color: muted, fontSize: 13)),
                  const SizedBox(height: 34),
                  if (!_failed) SizedBox(width: 140, child: ClipRRect(
                      borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(
                      value: reduceMotion ? 0.5 : null, minHeight: 4, color: blue, backgroundColor: pale))),
                  const SizedBox(height: 14),
                  Text(_message, textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 13)),
                  if (_failed) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(style: OutlinedButton.styleFrom(foregroundColor: blue), onPressed: _connect, icon: const Icon(Icons.refresh), label: const Text('Retry')),
                  ],
                  const SizedBox(height: 40),
                  Text(admin ? 'Registrar Administration' : 'Student Appointment System', style: TextStyle(color: muted, fontSize: 11, letterSpacing: 0.8)),
                ],
              )),
            ));
          })),
        ),
      ),
    );
  }
}
