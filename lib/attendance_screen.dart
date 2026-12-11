import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'main.dart'; // colours
import 'my_class_screen.dart'; // Learner, goToSignIn

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key, required this.learners, required this.classLabel});
  final List<Learner> learners; // the class, from the server (or saved on the phone)
  final String classLabel;

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  final DateTime _today = DateTime.now();
  // Everyone starts as present; the teacher taps only the absent ones.
  final Map<String, bool> _present = {};
  List<String> _waiting = []; // saved days not yet sent to the server
  bool _loading = true;
  bool _savedToday = false;
  bool _syncing = false;

  static String _two(int n) => n.toString().padLeft(2, '0');
  String get _dayKey => 'att_${_today.year}-${_two(_today.month)}-${_two(_today.day)}';

  String get _dateLabel {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${days[_today.weekday - 1]} ${_today.day} ${months[_today.month - 1]}';
  }

  @override
  void initState() {
    super.initState();
    _addLearners();
    _load();
  }

  // The class list can arrive from the server after this screen is built: add any new learners as present.
  @override
  void didUpdateWidget(covariant AttendanceScreen old) {
    super.didUpdateWidget(old);
    _addLearners();
  }

  void _addLearners() {
    for (final l in widget.learners) {
      _present.putIfAbsent(l.id, () => true);
    }
  }

  // Read today's register from the phone, if it was saved before.
  Future<void> _load() async {
    var waiting = <String>[];
    var savedToday = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_dayKey);
      if (saved != null) {
        final map = jsonDecode(saved) as Map<String, dynamic>;
        map.forEach((id, value) => _present[id] = value as bool);
        savedToday = true;
      }
      waiting = prefs.getStringList('waiting_sync') ?? [];
    } catch (e) {
      debugPrint('Could not read saved attendance: $e'); // start fresh instead of spinning forever
    }
    if (!mounted) return;
    setState(() {
      _waiting = waiting;
      _savedToday = savedToday;
      _loading = false;
    });
  }

  // Save today's register on the phone, then try to send it straight away.
  Future<void> _save() async {
    final ids = widget.learners.map((l) => l.id).toSet();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_dayKey, jsonEncode({for (final e in _present.entries) if (ids.contains(e.key)) e.key: e.value}));
    final waiting = {...(prefs.getStringList('waiting_sync') ?? <String>[]), _dayKey}.toList()..sort();
    await prefs.setStringList('waiting_sync', waiting);
    if (!mounted) return;
    setState(() {
      _waiting = waiting;
      _savedToday = true;
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Register saved on this phone. Sending…')));
    await _sync();
  }

  // Send every saved day that is waiting. Days that arrive are removed from the waiting list.
  Future<void> _sync() async {
    if (_waiting.isEmpty || _syncing) return;
    setState(() => _syncing = true);
    final prefs = await SharedPreferences.getInstance();
    final days = <Map<String, dynamic>>[];
    for (final key in _waiting) {
      final s = prefs.getString(key);
      if (s != null) days.add({'date': key.substring(4), 'present': jsonDecode(s)});
    }
    String message;
    try {
      final r = await Api.sendAttendance(days);
      await prefs.setStringList('waiting_sync', []);
      if (mounted) setState(() => _waiting = []);
      message = 'Attendance sent to ANGAZA: ${r['saved']} records for ${days.length} day(s).';
    } on ApiException catch (e) {
      if (e.signedOut && mounted) {
        goToSignIn(context, 'Your sign-in has expired. Your attendance is still saved on this phone.');
        return;
      }
      message = e.message; // still waiting; nothing is lost
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final learners = widget.learners;
    final absent = learners.where((l) => _present[l.id] == false).length;
    final present = learners.length - absent;

    return SafeArea(
      child: Column(
        children: [
          // Header
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(widget.classLabel, style: const TextStyle(color: ink2, fontSize: 14)),
                      const Text('Attendance', style: TextStyle(color: navy, fontSize: 28, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFFC5CAD6)),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(children: [
                      const Icon(Icons.calendar_today, size: 18, color: navy),
                      const SizedBox(width: 6),
                      Text(_dateLabel, style: const TextStyle(color: navy, fontSize: 15, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 12),
                // Sync banner
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
                  decoration: BoxDecoration(
                    color: _waiting.isEmpty ? const Color(0xFFE3F1E8) : const Color(0xFFFBF1D9),
                    border: Border.all(color: _waiting.isEmpty ? const Color(0xFFB9DCC6) : const Color(0xFFF0D9A6)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(children: [
                    Icon(_waiting.isEmpty ? Icons.cloud_done : Icons.cloud_upload,
                        color: _waiting.isEmpty ? const Color(0xFF1E5E3A) : const Color(0xFF7A4A06)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _waiting.isEmpty
                            ? (_savedToday ? 'All attendance sent to ANGAZA.' : 'Tap Save when the register is done.')
                            : '${_waiting.length} day(s) saved on this phone, waiting to send.',
                        style: TextStyle(
                            color: _waiting.isEmpty ? const Color(0xFF1E5E3A) : const Color(0xFF7A4A06), fontSize: 14),
                      ),
                    ),
                    if (_waiting.isNotEmpty)
                      TextButton(
                        onPressed: _syncing ? null : _sync,
                        child: _syncing
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Text('Send now'),
                      ),
                  ]),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Text('$present present', style: const TextStyle(color: navy, fontSize: 15, fontWeight: FontWeight.w700)),
                  const SizedBox(width: 16),
                  Text('$absent absent', style: const TextStyle(color: danger, fontSize: 15, fontWeight: FontWeight.w700)),
                  const SizedBox(width: 16),
                  Text('${learners.length} learners', style: const TextStyle(color: ink2, fontSize: 15)),
                ]),
              ],
            ),
          ),
          // One row per learner
          Expanded(
            child: learners.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('Your class list has not loaded yet. Open "My class" while online.',
                          textAlign: TextAlign.center, style: TextStyle(color: ink2, fontSize: 15)),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                    itemCount: learners.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final id = learners[index].id;
                      return _row(id, _present[id] ?? true);
                    },
                  ),
          ),
          // Save button
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: learners.isEmpty ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: navy,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: Text(_savedToday ? "Update today's register" : "Save today's register",
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String id, bool isPresent) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE3E6EC)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(child: Text(id, style: const TextStyle(color: navy, fontSize: 16, fontWeight: FontWeight.w700))),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: true, label: Text('Present')),
              ButtonSegment(value: false, label: Text('Absent')),
            ],
            selected: {isPresent},
            onSelectionChanged: (choice) => setState(() => _present[id] = choice.first),
            style: ButtonStyle(
              backgroundColor: WidgetStateProperty.resolveWith((states) {
                if (!states.contains(WidgetState.selected)) return Colors.white;
                return isPresent ? const Color(0xFF2F7A4D) : danger;
              }),
              foregroundColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.selected) ? Colors.white : const Color(0xFF3D4560)),
            ),
          ),
        ],
      ),
    );
  }
}
