import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'main.dart'; // colours
import 'my_class_screen.dart'; // goToSignIn

// Answer options: the same wording as the web registration form.
const headIsOptions = [
  'Parent',
  'Grandparent',
  'Older brother or sister',
  'Uncle or aunt',
  'Step-parent',
  'Other relative',
  'Not related (foster parent, employer, guardian)',
];
const aliveOptions = ['Yes', 'No', "Don't know"];
const eduOptions = [
  'None',
  'P1–P3',
  'P4–P6',
  'Completed P7',
  'S1–S3',
  'Completed S4',
  'S5–S6',
  'Tertiary (certificate, diploma or degree)',
  "Don't know",
];
const assetOptions = [
  'Mobile phone',
  'Smartphone',
  'Internet',
  'Bank account',
  'Mobile money',
  'Land',
  'Land title',
  'PDM support',
  "Older persons' grant",
];

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, required this.user, this.onSynced});
  final AppUser user;
  final VoidCallback? onSynced; // refresh the class list after new learners arrive on the server

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  static const _titles = [
    'The learner',
    'The home',
    'Brothers and sisters',
    'Check and save',
  ];
  int _step = 0;
  int _waiting = 0; // learners saved on the phone, not yet synced
  bool _syncing = false;
  String get _classLabel => widget.user.classId.isNotEmpty ? widget.user.classId : widget.user.schoolId;
  late Map<String, dynamic> a = _blank(); // the answers

  Map<String, dynamic> _blank() => {
    'sex': null,
    'age': 10,
    'head_is': null,
    'mother_alive': null,
    'father_alive': null,
    'mother_home': null,
    'father_home': null,
    'hh_adults': 2,
    'kids_0_5': 0,
    'kids_6_16': 1,
    'elderly_60': 0,
    'head_edu': null,
    'assets': <String>[],
    'sib_6_12': 0,
    'sib_6_12_school': 0,
    'sib_13_16': 0,
    'sib_13_16_school': 0,
  };

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      if (!mounted) return;
      setState(
        () => _waiting = (prefs.getStringList('pending_learners') ?? []).length,
      );
    });
  }

  bool get _provisional => a.values.contains("Don't know");

  // What is still missing on this step? null means the step is complete.
  String? _missing() {
    if (_step == 0) {
      if (a['sex'] == null) return 'Choose boy or girl.';
      if (a['head_is'] == null) return 'Choose who heads the home.';
      if (a['mother_alive'] == null || a['father_alive'] == null) {
        return 'Answer whether the mother and father are alive (choose "? Not sure" if unsure).';
      }
    }
    if (_step == 1) {
      if (a['mother_home'] == null || a['father_home'] == null) {
        return 'Say whether the mother and father live in the home.';
      }
      if (a['head_edu'] == null)
        return 'Choose the education of the head of the home.';
    }
    return null;
  }

  void _next() {
    final missing = _missing();
    if (missing != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(missing)));
      return;
    }
    setState(() => _step++);
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList('pending_learners') ?? [];
    final id =
        'N${(DateTime.now().millisecondsSinceEpoch % 100000).toString().padLeft(5, '0')}';
    final record = {
      ...a,
      'learner_id': id,
      'class_id': widget.user.classId,
      'saved_at': DateTime.now().toIso8601String(),
      'provisional': _provisional,
    };
    list.add(jsonEncode(record));
    await prefs.setStringList('pending_learners', list);
    if (!mounted) return;
    setState(() {
      _waiting = list.length;
      a = _blank();
      _step = 0;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Learner saved on this phone. Sending to ANGAZA…')),
    );
    await _sync();
  }

  // Send every learner saved on this phone. The server returns each learner's real ID and risk.
  // Sending twice is safe: the server recognises a learner it already has (by the phone ID).
  Future<void> _sync() async {
    if (_syncing) return;
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList('pending_learners') ?? [];
    if (list.isEmpty) return;
    setState(() => _syncing = true);
    String message;
    try {
      final records = [for (final s in list) jsonDecode(s) as Map<String, dynamic>];
      final r = await Api.sendLearners(<Map<String, dynamic>>[
        for (final rec in records) <String, dynamic>{'phone_id': rec['learner_id'], 'answers': rec, 'urban': false},
      ]);
      final done = (r['registered'] as List).cast<Map<String, dynamic>>();
      final doneIds = {for (final d in done) d['phone_id']};
      final left = [for (final s in list) if (!doneIds.contains((jsonDecode(s) as Map)['learner_id'])) s];
      await prefs.setStringList('pending_learners', left);
      if (mounted) setState(() => _waiting = left.length);
      final scored = done.where((d) => d['tier'] != null).toList();
      message = scored.isEmpty
          ? 'Learners sent to ANGAZA.'
          : scored.map((d) => '${d['learner_id']}: ${d['risk']}% ${d['tier']}${d['provisional'] == true ? ' (provisional)' : ''}').join(' · ');
      widget.onSynced?.call();
    } on ApiException catch (e) {
      if (e.signedOut && mounted) {
        goToSignIn(context, 'Your sign-in has expired. Registered learners are still saved on this phone.');
        return;
      }
      message = e.message; // still saved on the phone; nothing is lost
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 6)));
    }
  }

  // ---------- small building blocks ----------
  Widget _question(String label, Widget answer) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF3D4560),
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          answer,
        ],
      ),
    );
  }

  // One answer from a list, shown as big buttons.
  Widget _choice(String key, List<String> options) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final o in options)
          ChoiceChip(
            label: Text(o == "Don't know" ? '? Not sure' : o),
            selected: a[key] == o,
            onSelected: (_) => setState(() => a[key] = o),
            showCheckmark: false,
            selectedColor: navy,
            backgroundColor: Colors.white,
            side: const BorderSide(color: Color(0xFFC5CAD6)),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            labelStyle: TextStyle(
              color: a[key] == o ? Colors.white : navy,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
      ],
    );
  }

  // A number with − and + buttons.
  Widget _counter(String key, {int min = 0, int max = 20}) {
    final v = a[key] as int;
    return Row(
      children: [
        IconButton.outlined(
          tooltip: 'Less',
          onPressed: v > min ? () => setState(() => a[key] = v - 1) : null,
          icon: const Icon(Icons.remove),
        ),
        SizedBox(
          width: 56,
          child: Text(
            '$v',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: navy,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        IconButton.outlined(
          tooltip: 'More',
          onPressed: v < max ? () => setState(() => a[key] = v + 1) : null,
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }

  Widget _note(String text) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFBF1D9),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xFF7A4A06),
          fontSize: 14,
          height: 1.45,
        ),
      ),
    );
  }

  String _show(Object? v) =>
      v == null ? '—' : (v == "Don't know" ? 'Not sure' : '$v');

   // Keep "in school" counts no bigger than the totals.
  void _fixSchoolCounts() {
    if ((a['sib_6_12_school'] as int) > (a['sib_6_12'] as int)) {
      a['sib_6_12_school'] = a['sib_6_12'];
    }
    if ((a['sib_13_16_school'] as int) > (a['sib_13_16'] as int)) {
      a['sib_13_16_school'] = a['sib_13_16'];
    }
  }

  // ---------- the four steps ----------
  List<Widget> _stepBody() {
    _fixSchoolCounts();
    final assets = a['assets'] as List<String>;
    switch (_step) {
      case 0:
        return [
          _question('Sex', _choice('sex', ['Boy', 'Girl'])),
          _question('Age in years', _counter('age', min: 5, max: 18)),
          _question(
            "The head of the home is the learner's…",
            _choice('head_is', headIsOptions),
          ),
          _question(
            'Is the mother alive?',
            _choice('mother_alive', aliveOptions),
          ),
          _question(
            'Is the father alive?',
            _choice('father_alive', aliveOptions),
          ),
          _note(
            'Not sure of an answer? Choose "? Not sure". ANGAZA uses the district\'s typical value '
            'and marks the score as provisional.',
          ),
        ];
      case 1:
        return [
          _question(
            'Does the mother live in the same home?',
            _choice('mother_home', ['Yes', 'No']),
          ),
          _question(
            'Does the father live in the same home?',
            _choice('father_home', ['Yes', 'No']),
          ),
          _question(
            'Adults aged 17–59 in the home',
            _counter('hh_adults', min: 1),
          ),
          _question('Children aged 0–5', _counter('kids_0_5')),
          _question(
            'Children aged 6–16 (including this learner)',
            _counter('kids_6_16', min: 1),
          ),
          _question('People aged 60 or more', _counter('elderly_60')),
          _question(
            'Highest education of the head of the home',
            _choice('head_edu', eduOptions),
          ),
          _question(
            'The household has… (tap all that apply)',
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final o in assetOptions)
                  FilterChip(
                    label: Text(o),
                    selected: assets.contains(o),
                    onSelected: (on) =>
                        setState(() => on ? assets.add(o) : assets.remove(o)),
                    selectedColor: const Color(0xFFE3F1E8),
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFFC5CAD6)),
                    labelStyle: const TextStyle(
                      color: navy,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
        ];
      case 2:
        return [
          _note(
            'Count brothers and sisters who live in the same home. Do not count this learner.',
          ),
          const SizedBox(height: 18),
          _question('Brothers and sisters aged 6–12', _counter('sib_6_12')),
          _question(
            '…how many of them are in school?',
            _counter('sib_6_12_school', max: a['sib_6_12'] as int),
          ),
          _question('Brothers and sisters aged 13–16', _counter('sib_13_16')),
          _question(
            '…how many of them are in school?',
            _counter('sib_13_16_school', max: a['sib_13_16'] as int),
          ),
        ];
      default:
        final rows = <(String, Object?)>[
          ('Sex', a['sex']),
          ('Age', a['age']),
          ('Head of the home', a['head_is']),
          ('Mother alive', a['mother_alive']),
          ('Father alive', a['father_alive']),
          ('Mother in the home', a['mother_home']),
          ('Father in the home', a['father_home']),
          (
            'Adults · 0–5 · 6–16 · 60+',
            '${a['hh_adults']} · ${a['kids_0_5']} · ${a['kids_6_16']} · ${a['elderly_60']}',
          ),
          ("Head's education", a['head_edu']),
          (
            'Household has',
            assets.isEmpty ? 'None of the listed items' : assets.join(', '),
          ),
          (
            'Siblings 6–12 in school',
            '${a['sib_6_12_school']} of ${a['sib_6_12']}',
          ),
          (
            'Siblings 13–16 in school',
            '${a['sib_13_16_school']} of ${a['sib_13_16']}',
          ),
        ];
        return [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: const Color(0xFFE3E6EC)),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                for (final r in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            r.$1,
                            style: const TextStyle(color: ink2, fontSize: 14),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _show(r.$2),
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              color: navy,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (_provisional) ...[
            _note(
              'Some answers are "not sure", so this learner\'s score will be marked provisional.',
            ),
            const SizedBox(height: 10),
          ],
          const Text(
            'The learner is saved on this phone first, then sent to the ANGAZA server, which works out '
            'the risk score. If there is no internet, it is sent later. No names are stored.',
            style: TextStyle(color: ink2, fontSize: 14, height: 1.45),
          ),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          // Header with step progress
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$_classLabel · Step ${_step + 1} of 4',
                  style: const TextStyle(color: ink2, fontSize: 14),
                ),
                Text(
                  _titles[_step],
                  style: const TextStyle(
                    color: navy,
                    fontSize: 28,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (var i = 0; i < 4; i++)
                      Expanded(
                        child: Container(
                          height: 6,
                          margin: EdgeInsets.only(right: i < 3 ? 6 : 0),
                          decoration: BoxDecoration(
                            color: i <= _step ? amber : const Color(0xFFE3E6EC),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                  ],
                ),
                if (_waiting > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '$_waiting learner(s) saved on this phone, waiting to send.',
                            style: const TextStyle(color: Color(0xFF7A4A06), fontSize: 13),
                          ),
                        ),
                        TextButton(
                          onPressed: _syncing ? null : _sync,
                          child: _syncing
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Text('Send now'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          // The questions for this step
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              children: _stepBody(),
            ),
          ),
          // Back / Next buttons
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: Row(
              children: [
                if (_step > 0) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setState(() => _step--),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        foregroundColor: navy,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Back',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: _step < 3 ? _next : _save,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      backgroundColor: navy,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      _step < 3
                          ? 'Next: ${_titles[_step + 1]} →'
                          : 'Save learner',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
