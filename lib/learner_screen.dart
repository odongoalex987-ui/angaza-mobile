import 'package:flutter/material.dart';

import 'api_client.dart';
import 'main.dart'; // colours
import 'my_class_screen.dart'; // Learner, colorsFor, goToSignIn

// ---------------- The data for one learner's page (from the server) ----------------
class Reason {
  const Reason(this.text, this.points);
  final String text;
  final int points; // how many percentage points this reason adds (SHAP)
}

enum ActionStatus {
  open('open', 'Open', Color(0xFFEEF1F6), Color(0xFF3D4560)),
  inProgress('in progress', 'In progress', Color(0xFFFBF1D9), Color(0xFF7A4A06)),
  done('done', 'Done', Color(0xFFE3F1E8), Color(0xFF1E5E3A)),
  approved('approved', 'Approved', Color(0xFFE3F1E8), Color(0xFF1E5E3A)),
  notPossible('not possible', 'Not possible', Color(0xFFF1F1F1), Color(0xFF5B6478));

  const ActionStatus(this.code, this.label, this.bg, this.fg);
  final String code; // the word the server stores
  final String label;
  final Color bg;
  final Color fg;

  static ActionStatus fromCode(String? c) =>
      ActionStatus.values.firstWhere((s) => s.code == c, orElse: () => ActionStatus.open);

  // A teacher taps through Open -> In progress -> Done -> Open (approval is for head teachers on the web)
  ActionStatus get next => switch (this) {
        ActionStatus.open => ActionStatus.inProgress,
        ActionStatus.inProgress => ActionStatus.done,
        _ => ActionStatus.open,
      };
}

class PlanAction {
  PlanAction(this.code, this.title, this.owner, this.status);
  final String code;
  final String title;
  final String owner;
  ActionStatus status; // can change, so not final
}

class LearnerDetails {
  LearnerDetails(this.reasons, this.context, this.urgency, this.actions, this.guide);
  final List<Reason> reasons;
  final String context;
  final String urgency;
  final List<PlanAction> actions;
  final List<String> guide; // conversation guide when no specific action applies

  factory LearnerDetails.fromJson(Map<String, dynamic> j) => LearnerDetails(
        [for (final r in (j['reasons'] as List? ?? [])) Reason(r['text'] as String, (r['points'] as num).toInt())],
        (j['context'] ?? '') as String,
        (j['urgency'] ?? '') as String,
        [
          for (final a in (j['actions'] as List? ?? []))
            PlanAction(a['code'] as String, (a['title'] ?? a['code']) as String, (a['owner'] ?? '') as String,
                ActionStatus.fromCode(a['status'] as String?))
        ],
        [for (final g in (j['guide'] as List? ?? [])) g.toString()],
      );
}

// ---------------- The Learner page ----------------
class LearnerScreen extends StatefulWidget {
  const LearnerScreen({super.key, required this.learner, required this.classLabel});
  final Learner learner;
  final String classLabel;

  @override
  State<LearnerScreen> createState() => _LearnerScreenState();
}

class _LearnerScreenState extends State<LearnerScreen> {
  LearnerDetails? d;
  String? _problem;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _problem = null);
    try {
      final j = await Api.learner(widget.learner.id);
      if (mounted) setState(() => d = LearnerDetails.fromJson(j));
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.signedOut) {
        goToSignIn(context, 'Your sign-in has expired. Please sign in again.');
        return;
      }
      setState(() => _problem = e.message);
    }
  }

  void _say(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _cycle(PlanAction a) async {
    final before = a.status;
    setState(() => a.status = a.status.next); // show the change at once
    try {
      await Api.setAction(widget.learner.id, a.code, a.status.code);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => a.status = before); // undo if the server did not save it
      _say(e.message);
    }
  }

  Future<void> _recordOutcome() async {
    const options = ['still attending', 'left', 'transferred', 'completed P7'];
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            child: Text('End of term ${currentTerm()}: what happened to ${widget.learner.id}?',
                style: const TextStyle(color: navy, fontSize: 17, fontWeight: FontWeight.w600)),
          ),
          for (final o in options)
            ListTile(
              title: Text(o[0].toUpperCase() + o.substring(1)),
              onTap: () => Navigator.pop(ctx, o),
            ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (choice == null || !mounted) return;
    try {
      await Api.recordOutcome(widget.learner.id, currentTerm(), choice);
      if (mounted) _say('Outcome saved: $choice. Thank you, this helps ANGAZA learn.');
    } on ApiException catch (e) {
      if (mounted) _say(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.learner;
    final c = colorsFor(l.tier);

    return Scaffold(
      backgroundColor: paper,
      appBar: AppBar(
        title: Text(widget.classLabel),
        backgroundColor: Colors.white,
        foregroundColor: navy,
        surfaceTintColor: Colors.white,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: RefreshIndicator(
            onRefresh: _load,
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
                          Text(l.id, style: const TextStyle(color: navy, fontSize: 28, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          _pill(l.isAlert ? '${l.tier} · alert' : l.tier, c.bg, c.fg),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('${l.risk}%',
                            style: TextStyle(color: c.bar, fontSize: 44, fontWeight: FontWeight.w700, height: 1)),
                        const SizedBox(height: 4),
                        const Text('chance of leaving', style: TextStyle(color: ink2, fontSize: 13)),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                RiskScale(risk: l.risk),
                if (l.provisional || l.lowCertainty) ...[
                  const SizedBox(height: 10),
                  Text(
                    [
                      if (l.provisional) 'Provisional: some answers were "not sure".',
                      if (l.lowCertainty) 'The model is less certain in this region; use your judgement.',
                    ].join(' '),
                    style: const TextStyle(color: Color(0xFF7A4A06), fontSize: 13),
                  ),
                ],
                const SizedBox(height: 20),

                if (d == null && _problem == null)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Column(children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 12),
                      Text('Working out why this learner is flagged…',
                          textAlign: TextAlign.center, style: TextStyle(color: ink2)),
                    ]),
                  ),
                if (_problem != null)
                  Column(children: [
                    Text(_problem!, style: const TextStyle(color: danger, fontSize: 15)),
                    TextButton(onPressed: _load, child: const Text('Try again')),
                  ]),

                if (d != null) ...[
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
                        const Text('Why this learner is flagged',
                            style: TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        if (d!.reasons.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 6),
                            child: Text('No risk factors stand out.', style: TextStyle(color: ink2, fontSize: 15)),
                          ),
                        for (final r in d!.reasons)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(children: [
                              Expanded(child: Text(r.text, style: const TextStyle(color: navy, fontSize: 15))),
                              Text('+${r.points} pts',
                                  style: const TextStyle(color: danger, fontSize: 15, fontWeight: FontWeight.w700)),
                            ]),
                          ),
                        if (d!.context.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text('Context: ${d!.context}', style: const TextStyle(color: ink2, fontSize: 14)),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Action plan
                  Row(children: [
                    const Expanded(
                      child: Text('Action plan', style: TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w600)),
                    ),
                    if (d!.urgency.isNotEmpty && l.isAlert) _pill(d!.urgency, danger, Colors.white),
                  ]),
                  const SizedBox(height: 10),
                  if (d!.actions.isEmpty) ...[
                    const Text('No specific action. Keep taking attendance and check in with the learner.',
                        style: TextStyle(color: ink2, fontSize: 15)),
                    for (final g in d!.guide)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text('• $g', style: const TextStyle(color: navy, fontSize: 14)),
                      ),
                  ],
                  for (final a in d!.actions)
                    Padding(padding: const EdgeInsets.only(bottom: 10), child: _actionCard(a)),
                  if (d!.actions.isNotEmpty)
                    const Text('Tap a status to update it. Changes are saved to ANGAZA.',
                        style: TextStyle(color: ink2, fontSize: 13)),
                  const SizedBox(height: 20),
                ],

                // Buttons
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _recordOutcome,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      backgroundColor: navy,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('Record end-of-term outcome',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pill(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(text, style: TextStyle(color: fg, fontSize: 14, fontWeight: FontWeight.w700)),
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
                Text(a.title, style: const TextStyle(color: navy, fontSize: 15, fontWeight: FontWeight.w700)),
                if (a.owner.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(a.owner, style: const TextStyle(color: ink2, fontSize: 13)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Material(
            color: a.status.bg,
            borderRadius: BorderRadius.circular(999),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => _cycle(a),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 40, minWidth: 64),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Center(
                    widthFactor: 1,
                    child: Text(a.status.label,
                        style: TextStyle(color: a.status.fg, fontSize: 13, fontWeight: FontWeight.w700)),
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
                        child: Row(children: [
                          Expanded(flex: 35, child: ColoredBox(color: Color(0xFF2F7A4D))),
                          Expanded(flex: 25, child: ColoredBox(color: Color(0xFFA16207))),
                          Expanded(flex: 15, child: ColoredBox(color: Color(0xFFC2410C))),
                          Expanded(flex: 25, child: ColoredBox(color: Color(0xFFB42318))),
                        ]),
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
                          boxShadow: const [BoxShadow(color: Color(0x8CE9A23B), blurRadius: 12, spreadRadius: 2)],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 4),
          const Row(children: [
            Expanded(flex: 35, child: Text('Lower', style: TextStyle(color: ink2, fontSize: 12))),
            Expanded(flex: 25, child: Text('Review', style: TextStyle(color: ink2, fontSize: 12))),
            Expanded(flex: 15, child: Text('High', style: TextStyle(color: ink2, fontSize: 12))),
            Expanded(flex: 25, child: Text('Critical', style: TextStyle(color: ink2, fontSize: 12))),
          ]),
        ],
      ),
    );
  }
}
