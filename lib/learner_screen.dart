import 'package:flutter/material.dart';

import 'main.dart'; // colours
import 'my_class_screen.dart'; // Learner and tierColors

// ---------------- The data for one learner's page ----------------
class Reason {
  const Reason(this.text, this.points);
  final String text;
  final int points; // how many percentage points this reason adds
}

enum ActionStatus {
  open('Open', Color(0xFFEEF1F6), Color(0xFF3D4560)),
  inProgress('In progress', Color(0xFFFBF1D9), Color(0xFF7A4A06)),
  done('Done', Color(0xFFE3F1E8), Color(0xFF1E5E3A));

  const ActionStatus(this.label, this.bg, this.fg);
  final String label;
  final Color bg;
  final Color fg;

  // Open -> In progress -> Done -> Open
  ActionStatus get next =>
      ActionStatus.values[(index + 1) % ActionStatus.values.length];
}

class PlanAction {
  PlanAction(this.title, this.owner, this.status);
  final String title;
  final String owner;
  ActionStatus status; // can change, so not final
}

class LearnerDetails {
  LearnerDetails(this.reasons, this.context, this.actions);
  final List<Reason> reasons;
  final String context;
  final List<PlanAction> actions;
}

// Demo details. In Stage 6 these come from the ANGAZA server.
LearnerDetails detailsFor(Learner l) {
  if (l.id == 'Learner 0142') {
    return LearnerDetails(
      const [
        Reason('Lives with: a non-relative', 14),
        Reason('Siblings 13–16 in school: 0%', 9),
        Reason('Mother in the home: No', 6),
      ],
      'Few young adults in the parish finished P7.',
      [
        PlanAction(
          'Child protection check',
          'Head teacher · needs approval',
          ActionStatus.inProgress,
        ),
        PlanAction(
          'Home visit with the family',
          'Class teacher',
          ActionStatus.open,
        ),
        PlanAction(
          'Weekly check-in with the learner',
          'Class teacher',
          ActionStatus.done,
        ),
      ],
    );
  }
  if (!l.isAlert) {
    return LearnerDetails(const [], 'No warning signs at the moment.', []);
  }
  return LearnerDetails(
    [
      Reason(l.reason, (l.risk / 7).round()),
      const Reason('Household owns few assets', 5),
      const Reason('Older siblings left before P7', 4),
    ],
    'Dropout in this district is above the national average.',
    [
      PlanAction(
        'Talk with the learner this week',
        'Class teacher',
        ActionStatus.open,
      ),
      PlanAction(
        'Call the parent or guardian',
        'Class teacher',
        ActionStatus.open,
      ),
    ],
  );
}

// ---------------- The Learner page ----------------
class LearnerScreen extends StatefulWidget {
  const LearnerScreen({super.key, required this.learner});
  final Learner learner;

  @override
  State<LearnerScreen> createState() => _LearnerScreenState();
}

class _LearnerScreenState extends State<LearnerScreen> {
  late final LearnerDetails d = detailsFor(widget.learner);

  void _soon(String what) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('$what comes in a later stage.')));
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.learner;
    final c = tierColors[l.tier]!;

    return Scaffold(
      backgroundColor: paper,
      appBar: AppBar(
        title: const Text('P5 · Class A'),
        backgroundColor: Colors.white,
        foregroundColor: navy,
        surfaceTintColor: Colors.white,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              // Name, risk level and percentage
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.id,
                          style: const TextStyle(
                            color: navy,
                            fontSize: 28,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        _pill(
                          l.isAlert ? '${l.tier} · alert sent' : l.tier,
                          c.bg,
                          c.fg,
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${l.risk}%',
                        style: TextStyle(
                          color: c.bar,
                          fontSize: 44,
                          fontWeight: FontWeight.w700,
                          height: 1,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'chance of leaving',
                        style: TextStyle(color: ink2, fontSize: 13),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              RiskScale(risk: l.risk),
              const SizedBox(height: 20),

              // Why flagged
              Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: const Color(0xFFE3E6EC)),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Why this learner is flagged',
                      style: TextStyle(
                        color: navy,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (d.reasons.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          'No risk factors stand out.',
                          style: TextStyle(color: ink2, fontSize: 15),
                        ),
                      ),
                    for (final r in d.reasons)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                r.text,
                                style: const TextStyle(
                                  color: navy,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            Text(
                              '+${r.points} pts',
                              style: const TextStyle(
                                color: danger,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      'Context: ${d.context}',
                      style: const TextStyle(color: ink2, fontSize: 14),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Action plan
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Action plan',
                      style: TextStyle(
                        color: navy,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (l.tier == 'Critical')
                    _pill('Act this week', danger, Colors.white),
                ],
              ),
              const SizedBox(height: 10),
              if (d.actions.isEmpty)
                const Text(
                  'No action needed. Keep taking attendance.',
                  style: TextStyle(color: ink2, fontSize: 15),
                ),
              for (final a in d.actions)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _actionCard(a),
                ),
              if (d.actions.isNotEmpty)
                const Text(
                  'Tap a status to update it.',
                  style: TextStyle(color: ink2, fontSize: 13),
                ),
              const SizedBox(height: 20),

              // Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _soon('School information'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        foregroundColor: navy,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'School info',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => _soon('Recording an outcome'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        backgroundColor: navy,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Record outcome',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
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

  Widget _pill(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(color: fg, fontSize: 14, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _actionCard(PlanAction a) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE3E6EC)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.title,
                  style: const TextStyle(
                    color: navy,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  a.owner,
                  style: const TextStyle(color: ink2, fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Material(
            color: a.status.bg,
            borderRadius: BorderRadius.circular(999),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => setState(() => a.status = a.status.next),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 40, minWidth: 64),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Center(
                    widthFactor: 1,
                    child: Text(
                      a.status.label,
                      style: TextStyle(
                        color: a.status.fg,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------- The sunrise risk scale ----------------
class RiskScale extends StatelessWidget {
  const RiskScale({super.key, required this.risk});
  final int risk;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Risk $risk percent',
      child: Column(
        children: [
          SizedBox(
            height: 28,
            child: LayoutBuilder(
              builder: (context, box) {
                final x = box.maxWidth * risk / 100; // where the sun sits
                return Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.centerLeft,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: const SizedBox(
                        height: 12,
                        child: Row(
                          children: [
                            Expanded(
                              flex: 35,
                              child: ColoredBox(color: Color(0xFF2F7A4D)),
                            ),
                            Expanded(
                              flex: 25,
                              child: ColoredBox(color: Color(0xFFA16207)),
                            ),
                            Expanded(
                              flex: 15,
                              child: ColoredBox(color: Color(0xFFC2410C)),
                            ),
                            Expanded(
                              flex: 25,
                              child: ColoredBox(color: Color(0xFFB42318)),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: x - 12,
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: amber,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x8CE9A23B),
                              blurRadius: 12,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 4),
          const Row(
            children: [
              Expanded(
                flex: 35,
                child: Text(
                  'Lower',
                  style: TextStyle(color: ink2, fontSize: 12),
                ),
              ),
              Expanded(
                flex: 25,
                child: Text(
                  'Review',
                  style: TextStyle(color: ink2, fontSize: 12),
                ),
              ),
              Expanded(
                flex: 15,
                child: Text(
                  'High',
                  style: TextStyle(color: ink2, fontSize: 12),
                ),
              ),
              Expanded(
                flex: 25,
                child: Text(
                  'Critical',
                  style: TextStyle(color: ink2, fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
