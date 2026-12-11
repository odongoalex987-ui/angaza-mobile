import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'api_client.dart';
import 'my_class_screen.dart';

void main() => runApp(const AngazaApp());

// ANGAZA colours (same as the mockup)
const navy = Color(0xFF1B2440);
const amber = Color(0xFFE9A23B);
const paper = Color(0xFFF5F6F8);
const ink2 = Color(0xFF5B6478);
const danger = Color(0xFFB42318);

// The whole app: colours, title, and the first screen to show.
class AngazaApp extends StatelessWidget {
  const AngazaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ANGAZA',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: navy, primary: navy),
        scaffoldBackgroundColor: paper,
      ),
      home: const StartScreen(),
    );
  }
}

// ---------------- Start: open the class directly if this phone is already signed in ----------------
class StartScreen extends StatefulWidget {
  const StartScreen({super.key});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  @override
  void initState() {
    super.initState();
    // wait for the first frame, then decide; never stay on this screen (any problem -> sign-in screen)
    WidgetsBinding.instance.addPostFrameCallback((_) => _go());
  }

  Future<void> _go() async {
    AppUser? user;
    String? note;
    try {
      user = await Api.savedUser().timeout(const Duration(seconds: 5));
    } catch (e) {
      user = null;
      note = 'Start-up note (please report): $e'; // shown on the sign-in screen so the cause can be found
    }
    if (!mounted) return;
    final u = user;
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => u == null ? SignInScreen(message: note) : MyClassScreen(user: u),
    ));
  }

  @override
  Widget build(BuildContext context) =>
      const Scaffold(backgroundColor: navy, body: Center(child: SunLogo(size: 72)));
}

// ---------------- Sign-in screen ----------------
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, this.message});
  final String? message; // e.g. "Your sign-in has expired"

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _hidePassword = true;
  bool _busy = false;
  late String? _error = widget.message;

  Future<void> _signIn() async {
    final user = _username.text.trim().toLowerCase();
    final pass = _password.text;
    if (user.isEmpty || pass.isEmpty) {
      setState(() => _error = 'Enter your username and password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final me = await Api.login(user, pass); // checked by the ANGAZA server, same account as the web
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => MyClassScreen(user: me)));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Unexpected problem (please report): $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  InputDecoration _box(String label) => InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: navy,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: LayoutBuilder(
            builder: (context, size) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: size.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Padding(
                        padding: EdgeInsets.fromLTRB(32, 72, 32, 32),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SunLogo(size: 64),
                            SizedBox(height: 16),
                            Text('ANGAZA',
                                style: TextStyle(
                                    color: Colors.white, fontSize: 44, fontWeight: FontWeight.w700, letterSpacing: 1)),
                            SizedBox(height: 8),
                            Text('See which learners may leave school, and act while there is time.',
                                style: TextStyle(color: Color(0xFFC9CEE0), fontSize: 18, height: 1.45)),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Container(
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                        ),
                        padding: const EdgeInsets.fromLTRB(28, 32, 28, 40),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text('Sign in',
                                style: TextStyle(color: navy, fontSize: 26, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 20),
                            TextField(
                              controller: _username,
                              enabled: !_busy,
                              autocorrect: false,
                              textInputAction: TextInputAction.next,
                              decoration: _box('Username'),
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _password,
                              enabled: !_busy,
                              obscureText: _hidePassword,
                              onSubmitted: (_) => _signIn(),
                              decoration: _box('Password').copyWith(
                                suffixIcon: IconButton(
                                  tooltip: _hidePassword ? 'Show password' : 'Hide password',
                                  icon: Icon(_hidePassword ? Icons.visibility : Icons.visibility_off),
                                  onPressed: () => setState(() => _hidePassword = !_hidePassword),
                                ),
                              ),
                            ),
                            if (_error != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Text(_error!, style: const TextStyle(color: danger, fontSize: 15)),
                              ),
                            const SizedBox(height: 24),
                            SizedBox(
                              height: 54,
                              child: FilledButton(
                                onPressed: _busy ? null : _signIn,
                                style: FilledButton.styleFrom(
                                  backgroundColor: navy,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                ),
                                child: _busy
                                    ? const SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
                                    : const Text('Sign in', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _busy
                                  ? 'Connecting to the ANGAZA server. If it has been idle, this can take up to a minute.'
                                  : 'Use the same username and password as the ANGAZA website. '
                                      'You stay signed in on this phone for 7 days.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: ink2, fontSize: 14, height: 1.5),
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
      ),
    );
  }
}

// ---------------- The rising-sun logo, drawn in code ----------------
class SunLogo extends StatelessWidget {
  const SunLogo({super.key, this.size = 64});
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'ANGAZA logo, a rising sun',
        child: CustomPaint(size: Size.square(size), painter: _SunPainter()),
      );
}

class _SunPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 40; // the logo is designed on a 40 x 40 grid
    Offset p(double x, double y) => Offset(x * s, y * s);

    canvas.drawCircle(
      p(20, 20),
      19 * s,
      Paint()
        ..color = const Color(0x8CE9A23B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5 * s,
    );
    canvas.drawArc(Rect.fromCircle(center: p(20, 24), radius: 11 * s), math.pi, math.pi, true, Paint()..color = amber);
    final ray = Paint()
      ..color = amber
      ..strokeWidth = 2 * s
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(p(20, 6), p(20, 10), ray);
    canvas.drawLine(p(9.5, 10.5), p(12.3, 13.3), ray);
    canvas.drawLine(p(30.5, 10.5), p(27.7, 13.3), ray);
    canvas.drawLine(p(5, 20), p(8.5, 20), ray);
    canvas.drawLine(p(35, 20), p(31.5, 20), ray);
    canvas.drawLine(
      p(7, 27.5),
      p(33, 27.5),
      Paint()
        ..color = const Color(0xFFF4F1E8)
        ..strokeWidth = 1.5 * s
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
