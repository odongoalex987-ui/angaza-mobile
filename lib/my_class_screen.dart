import 'package:flutter/material.dart';

import 'api_client.dart';
import 'attendance_screen.dart';
import 'learner_screen.dart';
import 'main.dart'; // ANGAZA colours and the sign-in screen
import 'register_screen.dart';

// ---------------- The data ----------------
// One learner, as the server sends them. No names: only a learner number.
class Learner {
  const Learner({
    required this.id,
    required this.reason,
    required this.risk,
    required this.tier,
    required this.alert,
    this.lowCertainty = false,
    this.provisional = false,
    this.openActions = 0,
  });

  final String id;
  final String reason; // the main reason, in plain words
  final int risk; // calibrated chance of leaving school, 0 to 100
  final String tier; // Critical / High / Review / Lower, decided by the SERVER (same as the web)
  final bool alert; // region-fair alert from the server
  final bool lowCertainty; // regions where the model is less certain (Eastern, Northern)
  final bool provisional; // some registration answers were "not sure"
  final int openActions;

  bool get isAlert => alert;

  factory Learner.fromJson(Map<String, dynamic> j) => Learner(
        id: j['learner_id'] as String,
        reason: (j['reason'] ?? '') as String,
        risk: (j['risk'] as num).toInt(),
        tier: (j['tier'] ?? 'Lower') as String,
        alert: j['alert'] == true,
        lowCertainty: j['low_certainty'] == true,
        provisional: j['provisional'] == true,
        openActions: (j['open_actions'] as num?)?.toInt() ?? 0,
      );
}

// Colours for each risk level: pill background, pill text, bar.
class TierColors {
  const TierColors(this.bg, this.fg, this.bar);
  final Color bg;
  final Color fg;
  final Color bar;
}

const tierColors = {
  'Critical': TierColors(Color(0xFFFBE4E1), Color(0xFF9B1C12), Color(0xFFB42318)),
  'High': TierColors(Color(0xFFFDEBDD), Color(0xFF9A3412), Color(0xFFC2410C)),
  'Review': TierColors(Color(0xFFFBF1D9), Color(0xFF7A4A06), Color(0xFFA16207)),
  'Lower': TierColors(Color(0xFFE3F1E8), Color(0xFF1E5E3A), Color(0xFF2F7A4D)),
};

TierColors colorsFor(String tier) => tierColors[tier] ?? tierColors['Lower']!;

/// Send the teacher back to sign in (used when the 7-day sign-in has expired).
void goToSignIn(BuildContext context, [String? message]) {
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => SignInScreen(message: message)),
    (_) => false,
  );
}

// ---------------- The screen ----------------
class MyClassScreen extends StatefulWidget {
  const MyClassScreen({super.key, required this.user});
  final AppUser user;

  @override
  State<MyClassScreen> createState() => _MyClassScreenState();
}

class _MyClassScreenState extends State<MyClassScreen> {
  int _tab = 0; // which bottom tab is open
  bool _alertsOnly = true;
  List<Learner> _learners = [];
  bool _loading = true;
  String? _problem; // shown above the list when the server could not be reached
  String? _updated; // when the list was last downloaded

  String get _classLabel => widget.user.classId.isNotEmpty ? widget.user.classId : 'All classes';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    // 1) show the list saved on the phone straight away (works offline)
    final (cached, savedAt) = await Api.cachedClass();
    if (mounted && cached.isNotEmpty) {
      setState(() {
        _learners = cached.map(Learner.fromJson).toList();
        _updated = savedAt;
        _loading = false;
      });
    }
    // 2) then ask the server for the latest scores
    await _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _problem = null);
    try {
      final list = await Api.classList();
      if (!mounted) return;
      setState(() {
        _learners = list.map(Learner.fromJson).toList();
        _updated = DateTime.now().toIso8601String();
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.signedOut) {
        goToSignIn(context, 'Your sign-in has expired. Please sign in again.');
        return;
      }
      setState(() => _problem = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _signOut() async {
    await Api.signOut();
    if (mounted) goToSignIn(context);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _classList(),
      AttendanceScreen(learners: _learners, classLabel: _classLabel),
      RegisterScreen(user: widget.user, onSynced: _refresh),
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
          NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'My class'),
          NavigationDestination(
              icon: Icon(Icons.event_available_outlined), selectedIcon: Icon(Icons.event_available), label: 'Attendance'),
          NavigationDestination(icon: Icon(Icons.add_circle_outline), selectedIcon: Icon(Icons.add_circle), label: 'Register'),
          NavigationDestination(icon: Icon(Icons.logout), label: 'Sign out'),
        ],
      ),
    );
  }

  Widget _classList() {
    final alerts = _learners.where((l) => l.isAlert).length;
    final critical = _learners.where((l) => l.tier == 'Critical').length;
    final shown = _alertsOnly ? _learners.where((l) => l.isAlert).toList() : _learners;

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
                  '${widget.user.schoolId} · signed in as ${widget.user.username}',
                  style: const TextStyle(color: Color(0xFFAEB5CC), fontSize: 14),
                ),
                const SizedBox(height: 4),
                Text(_classLabel,
                    style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w600)),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _tally('${_learners.length}', 'learners', Colors.white),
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
        if (_problem != null) _banner(_problem!),
        // Filter buttons
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
          child: Row(
            children: [
              _filter('Alerts only', _alertsOnly, () => setState(() => _alertsOnly = true)),
              const SizedBox(width: 8),
              _filter('All learners', !_alertsOnly, () => setState(() => _alertsOnly = false)),
              const Spacer(),
              IconButton(tooltip: 'Refresh', onPressed: _refresh, icon: const Icon(Icons.refresh, color: navy)),
            ],
          ),
        ),
        // The list of learners
        Expanded(
          child: _loading
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 16),
                      Text('Loading your class… If the server has been idle, this can take up to a minute.',
                          textAlign: TextAlign.center, style: TextStyle(color: ink2, fontSize: 15)),
                    ]),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _refresh,
                  child: shown.isEmpty
                      ? ListView(children: [
                          Padding(
                            padding: const EdgeInsets.all(32),
                            child: Text(
                              _learners.isEmpty
                                  ? 'No learners yet. Register a learner, or ask the administrator to check your class.'
                                  : 'No alerts in this class. Tap "All learners" to see everyone.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: ink2, fontSize: 15),
                            ),
                          ),
                        ])
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                          itemCount: shown.length + 1,
                          separatorBuilder: (context, index) => const SizedBox(height: 10),
                          itemBuilder: (context, index) => index < shown.length
                              ? LearnerCard(learner: shown[index], classLabel: _classLabel, onChanged: _refresh)
                              : Text(_updatedText(), textAlign: TextAlign.center, style: const TextStyle(color: ink2, fontSize: 13)),
                        ),
                ),
        ),
      ],
    );
  }

  String _updatedText() {
    final t = DateTime.tryParse(_updated ?? '');
    if (t == null) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    return 'Scores updated ${two(t.day)}/${two(t.month)} at ${two(t.hour)}:${two(t.minute)}. Pull down to refresh.';
  }

  Widget _banner(String text) => Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFBF1D9),
          border: Border.all(color: const Color(0xFFF0D9A6)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          const Icon(Icons.cloud_off, color: Color(0xFF7A4A06)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _learners.isEmpty ? text : '$text Showing the list saved on this phone.',
              style: const TextStyle(color: Color(0xFF7A4A06), fontSize: 14),
            ),
          ),
        ]),
      );

  Widget _tally(String value, String label, Color valueColour) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: const Color(0xFF26315A), borderRadius: BorderRadius.circular(12)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: TextStyle(color: valueColour, fontSize: 24, fontWeight: FontWeight.w700)),
            Text(label, style: const TextStyle(color: Color(0xFFC9CEE0), fontSize: 13)),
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
  const LearnerCard({super.key, required this.learner, required this.classLabel, this.onChanged});
  final Learner learner;
  final String classLabel;
  final VoidCallback? onChanged; // refresh the list after changes on the learner page

  @override
  Widget build(BuildContext context) {
    final c = colorsFor(learner.tier);
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => LearnerScreen(learner: learner, classLabel: classLabel)),
          );
          onChanged?.call();
        },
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
                        Text(learner.id, style: const TextStyle(color: navy, fontSize: 17, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(learner.reason, style: const TextStyle(color: ink2, fontSize: 14)),
                        if (learner.provisional || learner.lowCertainty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              [
                                if (learner.provisional) 'Provisional score',
                                if (learner.lowCertainty) 'Less certain in this region',
                              ].join(' · '),
                              style: const TextStyle(color: Color(0xFF7A4A06), fontSize: 12),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(999)),
                    child: Text(learner.tier, style: TextStyle(color: c.fg, fontSize: 14, fontWeight: FontWeight.w700)),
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
                    child: Text('${learner.risk}%',
                        textAlign: TextAlign.right,
                        style: const TextStyle(color: navy, fontSize: 15, fontWeight: FontWeight.w700)),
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
