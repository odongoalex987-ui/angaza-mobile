import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'main.dart'; // colours
import 'my_class_screen.dart'; // demoLearners

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  final DateTime _today = DateTime.now();
  // Everyone starts as present; the teacher taps only the absent ones.
  final Map<String, bool> _present = {for (final l in demoLearners) l.id: true};
  List<String> _waiting = []; // saved days not yet sent to the server
  bool _loading = true;
  bool _savedToday = false;

  static String _two(int n) => n.toString().padLeft(2, '0');
  String get _dayKey =>
      'att_${_today.year}-${_two(_today.month)}-${_two(_today.day)}';

  String get _dateLabel {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${days[_today.weekday - 1]} ${_today.day} ${months[_today.month - 1]}';
  }

  @override
  void initState() {
    super.initState();
    _load();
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
        map.forEach((id, value) {
          if (_present.containsKey(id)) _present[id] = value as bool;
        });
        savedToday = true;
      }
      waiting = prefs.getStringList('waiting_sync') ?? [];
    } catch (e) {
      debugPrint(
        'Could not read saved attendance: $e',
      ); // start fresh instead of spinning forever
    }
    if (!mounted) return;
    setState(() {
      _waiting = waiting;
      _savedToday = savedToday;
      _loading = false;
    });
  }

  // Save today's register on the phone and mark the day as waiting to sync.
  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_dayKey, jsonEncode(_present));
    final waiting = {
      ...(prefs.getStringList('waiting_sync') ?? <String>[]),
      _dayKey,
    }.toList()..sort();
    await prefs.setStringList('waiting_sync', waiting);
    if (!mounted) return;
    setState(() {
      _waiting = waiting;
      _savedToday = true;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Register saved on this phone.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    final absent = _present.values.where((p) => !p).length;
    final present = _present.length - absent;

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
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'P5 · Class A',
                            style: TextStyle(color: ink2, fontSize: 14),
                          ),
                          Text(
                            'Attendance',
                            style: TextStyle(
                              color: navy,
                              fontSize: 28,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFFC5CAD6)),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.calendar_today,
                            size: 18,
                            color: navy,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _dateLabel,
                            style: const TextStyle(
                              color: navy,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Offline / sync banner
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFBF1D9),
                    border: Border.all(color: const Color(0xFFF0D9A6)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.cloud_off, color: Color(0xFF7A4A06)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _waiting.isEmpty
                              ? 'Nothing saved yet. Tap Save when the register is done.'
                              : 'Saved on this phone — will sync when online. '
                                    '${_waiting.length} day(s) waiting.',
                          style: const TextStyle(
                            color: Color(0xFF7A4A06),
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      '$present present',
                      style: const TextStyle(
                        color: navy,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Text(
                      '$absent absent',
                      style: const TextStyle(
                        color: danger,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Text(
                      '${_present.length} learners',
                      style: const TextStyle(color: ink2, fontSize: 15),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // One row per learner
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              itemCount: demoLearners.length,
              separatorBuilder: (context, index) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final id = demoLearners[index].id;
                return _row(id, _present[id]!);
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
                onPressed: _save,
                style: FilledButton.styleFrom(
                  backgroundColor: navy,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  _savedToday
                      ? "Update today's register"
                      : "Save today's register",
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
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
          Expanded(
            child: Text(
              id,
              style: const TextStyle(
                color: navy,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: true, label: Text('Present')),
              ButtonSegment(value: false, label: Text('Absent')),
            ],
            selected: {isPresent},
            onSelectionChanged: (choice) =>
                setState(() => _present[id] = choice.first),
            style: ButtonStyle(
              backgroundColor: WidgetStateProperty.resolveWith((states) {
                if (!states.contains(WidgetState.selected)) return Colors.white;
                return isPresent ? const Color(0xFF2F7A4D) : danger;
              }),
              foregroundColor: WidgetStateProperty.resolveWith((states) {
                return states.contains(WidgetState.selected)
                    ? Colors.white
                    : const Color(0xFF3D4560);
              }),
            ),
          ),
        ],
      ),
    );
  }
}
