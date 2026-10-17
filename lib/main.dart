import 'dart:math' as math;

import 'package:flutter/material.dart';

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
      home: const SignInScreen(),
    );
  }
}

// ---------------- Sign-in screen ----------------
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _hidePassword = true;
  String? _error;

  void _signIn() {
    final user = _username.text.trim();
    final pass = _password.text;
    if (user.isEmpty || pass.isEmpty) {
      setState(() => _error = 'Enter your username and password.');
      return;
    }
    // For now any username and password works.
    // In Stage 3 we will check them against the ANGAZA server.
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => MyClassScreen(username: user)),
    );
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
                      // Top: logo, name and tagline on navy
                      const Padding(
                        padding: EdgeInsets.fromLTRB(32, 72, 32, 32),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SunLogo(size: 64),
                            SizedBox(height: 16),
                            Text(
                              'ANGAZA',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 44,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1,
                              ),
                            ),
                            SizedBox(height: 8),
                            Text(
                              'See which learners may leave school, and act while there is time.',
                              style: TextStyle(
                                color: Color(0xFFC9CEE0),
                                fontSize: 18,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      // Bottom: white sign-in card
                      Container(
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                        ),
                        padding: const EdgeInsets.fromLTRB(28, 32, 28, 40),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Sign in',
                              style: TextStyle(
                                color: navy,
                                fontSize: 26,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 20),
                            TextField(
                              controller: _username,
                              textInputAction: TextInputAction.next,
                              decoration: _box('Username'),
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _password,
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
                                onPressed: _signIn,
                                style: FilledButton.styleFrom(
                                  backgroundColor: navy,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                ),
                                child: const Text(
                                  'Sign in',
                                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'After the first sign-in, a 4-digit PIN opens the app, even without internet.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: ink2, fontSize: 14, height: 1.5),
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

    // faint outer ring
    canvas.drawCircle(
      p(20, 20),
      19 * s,
      Paint()
        ..color = const Color(0x8CE9A23B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5 * s,
    );
    // half sun above the horizon
    canvas.drawArc(
      Rect.fromCircle(center: p(20, 24), radius: 11 * s),
      math.pi,
      math.pi,
      true,
      Paint()..color = amber,
    );
    // rays
    final ray = Paint()
      ..color = amber
      ..strokeWidth = 2 * s
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(p(20, 6), p(20, 10), ray);
    canvas.drawLine(p(9.5, 10.5), p(12.3, 13.3), ray);
    canvas.drawLine(p(30.5, 10.5), p(27.7, 13.3), ray);
    canvas.drawLine(p(5, 20), p(8.5, 20), ray);
    canvas.drawLine(p(35, 20), p(31.5, 20), ray);
    // horizon line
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

// ---------------- Placeholder "My class" screen (Stage 2 builds it) ----------------
class MyClassScreen extends StatelessWidget {
  const MyClassScreen({super.key, required this.username});
  final String username;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My class'),
        backgroundColor: navy,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => const SignInScreen()),
            ),
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Welcome, $username.\nYour class list comes in Stage 2.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, color: navy, height: 1.5),
          ),
        ),
      ),
    );
  }
}