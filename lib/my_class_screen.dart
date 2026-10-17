import 'package:flutter/material.dart';

import 'main.dart'; // ANGAZA colours and the sign-in screen
import 'learner_screen.dart';
import 'attendance_screen.dart';
import 'register_screen.dart';

// ---------------- The data ----------------
// One learner, as the app sees them. No names: only a learner number.
class Learner {
  const Learner(this.id, this.reason, this.risk);
  final String id;
  final String reason; // the strongest reason, in plain words
  final int risk; // chance of leaving school, 0 to 100

  String get tier {
    if (risk >= 75) return 'Critical';
    if (risk >= 60) return 'High';
    if (risk >= 35) return 'Review';
    return 'Lower';
  }

  bool get isAlert => risk >= 35;
}

// Demo learners. In Stage 3 these will come from the ANGAZA server.
const demoLearners = [
  Learner('Learner 0142', 'Lives with a non-relative', 82),
  Learner('Learner 0087', 'Older siblings out of school', 79),
  Learner('Learner 0215', 'Mother has died · 6 days absent', 76),
  Learner('Learner 0033', 'Many young children at home', 68),
  Learner('Learner 0190', 'Parish: few finish P7', 63),
  Learner('Learner 0061', 'Father not in the home', 49),
  Learner('Learner 0204', 'Missed 3 days this month', 41),
  Learner('Learner 0228', 'No concerns', 22),
  Learner('Learner 0012', 'No concerns', 18),
  Learner('Learner 0175', 'No concerns', 12),
];

// Colours for each risk level: pill background, pill text, bar.
class TierColors {
  const TierColors(this.bg, this.fg, this.bar);
  final Color bg;
  final Color fg;
  final Color bar;
}

const tierColors = {
  'Critical': TierColors(
    Color(0xFFFBE4E1),
    Color(0xFF9B1C12),
    Color(0xFFB42318),
  ),
  'High': TierColors(Color(0xFFFDEBDD), Color(0xFF9A3412), Color(0xFFC2410C)),
  'Review': TierColors(Color(0xFFFBF1D9), Color(0xFF7A4A06), Color(0xFFA16207)),
  'Lower': TierColors(Color(0xFFE3F1E8), Color(0xFF1E5E3A), Color(0xFF2F7A4D)),
};

// ---------------- The screen ----------------
class MyClassScreen extends StatefulWidget {
  const MyClassScreen({super.key, required this.username});
  final String username;

  @override
  State<MyClassScreen> createState() => _MyClassScreenState();
}

class _MyClassScreenState extends State<MyClassScreen> {
  int _tab = 0; // which bottom tab is open
  bool _alertsOnly = true;

  void _signOut() {
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => const SignInScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _classList(),
      const AttendanceScreen(),
      const RegisterScreen(),
    ];

    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SizedBox.expand(child: IndexedStack(index: _tab, children: pages)),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) {
          if (i == 3) {
            _signOut();
            return;
          }
          setState(() => _tab = i);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.groups_outlined),
            selectedIcon: Icon(Icons.groups),
            label: 'My class',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_available_outlined),
            selectedIcon: Icon(Icons.event_available),
            label: 'Attendance',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle_outline),
            selectedIcon: Icon(Icons.add_circle),
            label: 'Register',
          ),
          NavigationDestination(icon: Icon(Icons.logout), label: 'Sign out'),
        ],
      ),
    );
  }

  Widget _classList() {
    final alerts = demoLearners.where((l) => l.isAlert).length;
    final critical = demoLearners.where((l) => l.tier == 'Critical').length;
    final shown = _alertsOnly
        ? demoLearners.where((l) => l.isAlert).toList()
        : demoLearners;

    return Column(
      children: [
        // Navy header
        Container(
          width: double.infinity,
          color: navy,
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 22),
          child: SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Gulu City · School 01 · signed in as ${widget.username}',
                  style: const TextStyle(
                    color: Color(0xFFAEB5CC),
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'P5 · Class A',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _tally('${demoLearners.length}', 'learners', Colors.white),
                    const SizedBox(width: 8),
                    _tally('$alerts', 'alerts', const Color(0xFFF2B14C)),
                    const SizedBox(width: 8),
                    _tally('$critical', 'critical', const Color(0xFFFF8A7A)),
                  ],
                ),
              ],
            ),
          ),
        ),
        // Filter buttons
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
          child: Row(
            children: [
              _filter(
                'Alerts only',
                _alertsOnly,
                () => setState(() => _alertsOnly = true),
              ),
              const SizedBox(width: 8),
              _filter(
                'All learners',
                !_alertsOnly,
                () => setState(() => _alertsOnly = false),
              ),
            ],
          ),
        ),
        // The list of learners
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
            itemCount: shown.length,
            separatorBuilder: (context, index) => const SizedBox(height: 10),
            itemBuilder: (context, index) => LearnerCard(learner: shown[index]),
          ),
        ),
      ],
    );
  }

  Widget _tally(String value, String label, Color valueColour) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF26315A),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: TextStyle(
                color: valueColour,
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              label,
              style: const TextStyle(color: Color(0xFFC9CEE0), fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filter(String label, bool selected, VoidCallback onTap) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      selectedColor: navy,
      backgroundColor: Colors.white,
      shape: const StadiumBorder(),
      side: const BorderSide(color: Color(0xFFC5CAD6)),
      labelStyle: TextStyle(
        color: selected ? Colors.white : const Color(0xFF3D4560),
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    );
  }
}

// ---------------- One learner card ----------------
class LearnerCard extends StatelessWidget {
  const LearnerCard({super.key, required this.learner});
  final Learner learner;

  @override
  Widget build(BuildContext context) {
    final c = tierColors[learner.tier]!;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => LearnerScreen(learner: learner)),
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFE3E6EC)),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          learner.id,
                          style: const TextStyle(
                            color: navy,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          learner.reason,
                          style: const TextStyle(color: ink2, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: c.bg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      learner.tier,
                      style: TextStyle(
                        color: c.fg,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: learner.risk / 100,
                        minHeight: 8,
                        backgroundColor: const Color(0xFFE9EBF0),
                        color: c.bar,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 44,
                    child: Text(
                      '${learner.risk}%',
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        color: navy,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------- Placeholder for tabs we build later ----------------
class ComingSoon extends StatelessWidget {
  const ComingSoon({super.key, required this.title, required this.stage});
  final String title;
  final String stage;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        '$title\ncomes in $stage.',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 18, color: navy, height: 1.5),
      ),
    );
  }
}
