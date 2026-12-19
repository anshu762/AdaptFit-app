const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _daysShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String dayName(int index) => _days[index.clamp(0, 6)];
String dayShort(int index) => _daysShort[index.clamp(0, 6)];

DateTime? parseIso(String s) {
  final p = s.split('-');
  if (p.length != 3) return null;
  final y = int.tryParse(p[0]);
  final m = int.tryParse(p[1]);
  final d = int.tryParse(p[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime(y, m, d);
}

String toIso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// "Sat 19 Dec"
String prettyDate(String iso) {
  final d = parseIso(iso);
  if (d == null) return iso;
  return '${_daysShort[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';
}

/// "19 Dec"
String shortDate(String iso) {
  final d = parseIso(iso);
  if (d == null) return iso;
  return '${d.day} ${_months[d.month - 1]}';
}

/// Index of today's weekday, Monday = 0 (matches the API's day_index).
int todayIndex() => DateTime.now().weekday - 1;

String todayIso() => toIso(DateTime.now());

/// Monday of the current week as an ISO date (matches the API's week_start).
String mondayIso() {
  final n = DateTime.now();
  return toIso(DateTime(n.year, n.month, n.day).subtract(Duration(days: n.weekday - 1)));
}

String titleCase(String s) {
  if (s.isEmpty) return s;
  final spaced = s.replaceAll('_', ' ');
  return spaced[0].toUpperCase() + spaced.substring(1);
}

const _patternLabels = {
  'push_horizontal': 'Horizontal push',
  'push_vertical': 'Overhead push',
  'pull_horizontal': 'Horizontal pull',
  'pull_vertical': 'Vertical pull',
  'shoulder_health': 'Shoulder health',
  'accessory': 'Accessory',
  'grip': 'Grip',
  'core_anti_rotation': 'Anti-rotation core',
  'core_rotation': 'Rotational core',
  'core_anti_extension': 'Anti-extension core',
  'trunk_stability': 'Trunk stability',
  'hinge': 'Hip hinge',
  'lower_push': 'Lower body',
  'power_throw': 'Power',
  'conditioning': 'Conditioning',
  'mobility': 'Mobility',
};

String patternLabel(String p) => _patternLabels[p] ?? titleCase(p);

String regionLabel(String r) => titleCase(r);

String formatDuration(int sec) {
  if (sec < 60) return '${sec}s';
  final m = sec ~/ 60;
  final s = sec % 60;
  return s == 0 ? '$m min' : '$m min ${s}s';
}

String clock(int sec) {
  final m = (sec ~/ 60).toString().padLeft(2, '0');
  final s = (sec % 60).toString().padLeft(2, '0');
  return '$m:$s';
}

String formatLoad(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

String initialsOf(String email) {
  final name = email.split('@').first;
  if (name.isEmpty) return '?';
  return name.substring(0, name.length >= 2 ? 2 : 1).toUpperCase();
}

const _modeLabels = {
  'progress': 'Progressing',
  'maintain': 'Maintaining',
  'deload': 'Recovery week',
  'reduce_volume': 'Lighter volume',
  'hold_pain': 'Holding after pain',
};

String modeLabel(String m) => _modeLabels[m] ?? titleCase(m);

const _warningText = {
  'no_eligible_exercises':
      'No exercises match your ability profile, pain areas and equipment yet. Adjust your profile or add equipment.',
  'limited_exercise_options':
      'Your profile leaves fewer exercise options, so some sessions are short. Adding equipment unlocks more.',
};

String warningText(String code) {
  if (code.startsWith('session_skipped_')) {
    return 'One session could not be built because no safe exercises were available for it.';
  }
  return _warningText[code] ?? titleCase(code);
}
