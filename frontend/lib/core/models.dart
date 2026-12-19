// Typed models for API payloads. All parsing is defensive: a missing or oddly
// typed field never crashes a screen.

double? _d(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

int? _i(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString());
}

List<String> _strings(dynamic v) =>
    v is List ? v.map((e) => e.toString()).toList() : <String>[];

Map<String, dynamic> _map(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

List<Map<String, dynamic>> _maps(dynamic v) =>
    v is List ? v.map((e) => _map(e)).toList() : <Map<String, dynamic>>[];

class AppUser {
  AppUser({required this.id, required this.email, required this.role, this.onboardingDone = false});

  final int id;
  final String email;
  final String role;
  bool onboardingDone;

  bool get isCoach => role == 'coach';

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: _i(j['id']) ?? 0,
        email: (j['email'] ?? '').toString(),
        role: (j['role'] ?? 'athlete').toString(),
        onboardingDone: j['onboarding_done'] == true,
      );
}

class Choice {
  const Choice(this.id, this.label, [this.hint]);
  final String id;
  final String label;
  final String? hint;

  factory Choice.fromJson(Map<String, dynamic> j) =>
      Choice((j['id'] ?? '').toString(), (j['label'] ?? '').toString(), j['hint']?.toString());
}

class Options {
  Options({
    required this.sports,
    required this.goals,
    required this.experience,
    required this.mobilityTypes,
    required this.abilities,
    required this.abilityLevels,
    required this.painAreas,
    required this.flags,
  });

  final List<Choice> sports;
  final List<Choice> goals;
  final List<Choice> experience;
  final List<Choice> mobilityTypes;
  final List<Choice> abilities;
  final List<Choice> abilityLevels;
  final List<Choice> painAreas;
  final Map<String, dynamic> flags;

  bool flag(String key) => flags[key] == true;

  factory Options.fromJson(Map<String, dynamic> j) {
    List<Choice> list(String k) => _maps(j[k]).map(Choice.fromJson).toList();
    return Options(
      sports: list('sports'),
      goals: list('goals'),
      experience: list('experience'),
      mobilityTypes: list('mobility_types'),
      abilities: list('abilities'),
      abilityLevels: list('ability_levels'),
      painAreas: list('pain_areas'),
      flags: _map(j['flags']),
    );
  }

  String labelOf(List<Choice> list, String? id) {
    for (final c in list) {
      if (c.id == id) return c.label;
    }
    return id ?? '';
  }
}

class EquipmentItem {
  EquipmentItem({required this.id, required this.slug, required this.name, required this.isCustom, this.equivalentSlug});

  final int id;
  final String slug;
  final String name;
  final bool isCustom;
  final String? equivalentSlug;

  factory EquipmentItem.fromJson(Map<String, dynamic> j) => EquipmentItem(
        id: _i(j['id']) ?? 0,
        slug: (j['slug'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        isCustom: j['is_custom'] == true,
        equivalentSlug: j['equivalent_slug']?.toString(),
      );
}

class AthleteInfo {
  AthleteInfo({required this.sport, required this.goal, required this.experience, required this.daysPerWeek, required this.sessionMinutes});

  final String sport;
  final String goal;
  final String experience;
  final int daysPerWeek;
  final int sessionMinutes;

  factory AthleteInfo.fromJson(Map<String, dynamic> j) => AthleteInfo(
        sport: (j['sport'] ?? '').toString(),
        goal: (j['goal'] ?? '').toString(),
        experience: (j['experience'] ?? '').toString(),
        daysPerWeek: _i(j['days_per_week']) ?? 3,
        sessionMinutes: _i(j['session_minutes']) ?? 45,
      );
}

class AbilityInfo {
  AbilityInfo({required this.mobilityType, required this.limitations, required this.painAreas, required this.excludedIds});

  final String mobilityType;
  final Map<String, int> limitations;
  final List<String> painAreas;
  final List<int> excludedIds;

  factory AbilityInfo.fromJson(Map<String, dynamic> j) {
    final lim = <String, int>{};
    _map(j['limitations']).forEach((k, v) => lim[k] = _i(v) ?? 0);
    return AbilityInfo(
      mobilityType: (j['mobility_type'] ?? 'other').toString(),
      limitations: lim,
      painAreas: _strings(j['pain_areas']),
      excludedIds: (j['excluded_exercise_ids'] is List)
          ? (j['excluded_exercise_ids'] as List).map((e) => _i(e) ?? 0).toList()
          : <int>[],
    );
  }
}

class ProfileData {
  ProfileData({this.athlete, this.ability, this.equipment = const []});

  final AthleteInfo? athlete;
  final AbilityInfo? ability;
  final List<EquipmentItem> equipment;

  factory ProfileData.fromJson(Map<String, dynamic> j) => ProfileData(
        athlete: j['athlete'] is Map ? AthleteInfo.fromJson(_map(j['athlete'])) : null,
        ability: j['ability'] is Map ? AbilityInfo.fromJson(_map(j['ability'])) : null,
        equipment: _maps(j['equipment']).map(EquipmentItem.fromJson).toList(),
      );
}

class Reason {
  Reason(this.code, this.text);
  final String code;
  final String text;
}

class Exercise {
  Exercise({
    required this.id,
    required this.slug,
    required this.name,
    required this.bodyRegion,
    required this.pattern,
    required this.mode,
    required this.difficulty,
    required this.instructions,
    required this.equipmentNeeded,
    required this.abilitiesRequired,
    required this.jointsLoaded,
    required this.sportTags,
    required this.coachReviewed,
    this.defaultDurationSec,
    this.eligible = true,
    this.reasons = const [],
  });

  final int id;
  final String slug;
  final String name;
  final String bodyRegion;
  final String pattern;
  final String mode;
  final int difficulty;
  final String instructions;
  final List<String> equipmentNeeded;
  final Map<String, int> abilitiesRequired;
  final List<String> jointsLoaded;
  final List<String> sportTags;
  final bool coachReviewed;
  final int? defaultDurationSec;
  final bool eligible;
  final List<Reason> reasons;

  bool get isTimed => mode == 'time';

  factory Exercise.fromJson(Map<String, dynamic> j) {
    final req = <String, int>{};
    _map(j['abilities_required']).forEach((k, v) => req[k] = _i(v) ?? 0);
    return Exercise(
      id: _i(j['id']) ?? 0,
      slug: (j['slug'] ?? '').toString(),
      name: (j['name'] ?? '').toString(),
      bodyRegion: (j['body_region'] ?? '').toString(),
      pattern: (j['pattern'] ?? '').toString(),
      mode: (j['mode'] ?? 'reps').toString(),
      difficulty: _i(j['difficulty']) ?? 1,
      instructions: (j['instructions'] ?? '').toString(),
      equipmentNeeded: _strings(j['equipment_needed']),
      abilitiesRequired: req,
      jointsLoaded: _strings(j['joints_loaded']),
      sportTags: _strings(j['sport_tags']),
      coachReviewed: j['coach_reviewed'] == true,
      defaultDurationSec: _i(j['default_duration_sec']),
      eligible: j['eligible'] != false,
      reasons: _maps(j['reasons'])
          .map((r) => Reason((r['code'] ?? '').toString(), (r['text'] ?? '').toString()))
          .toList(),
    );
  }
}

class PlanExercise {
  PlanExercise({
    required this.id,
    required this.exerciseId,
    required this.name,
    required this.pattern,
    required this.mode,
    required this.instructions,
    required this.sets,
    required this.targetRpe,
    required this.restSec,
    this.reps,
    this.durationSec,
    this.targetLoad,
    this.notes,
    this.substitutedFrom,
  });

  final int id;
  final int exerciseId;
  final String name;
  final String pattern;
  final String mode;
  final String instructions;
  final int sets;
  final int? reps;
  final int? durationSec;
  final double? targetLoad;
  final double targetRpe;
  final int restSec;
  final String? notes;
  final int? substitutedFrom;

  bool get isTimed => mode == 'time';

  factory PlanExercise.fromJson(Map<String, dynamic> j) => PlanExercise(
        id: _i(j['id']) ?? 0,
        exerciseId: _i(j['exercise_id']) ?? 0,
        name: (j['name'] ?? '').toString(),
        pattern: (j['pattern'] ?? '').toString(),
        mode: (j['mode'] ?? 'reps').toString(),
        instructions: (j['instructions'] ?? '').toString(),
        sets: _i(j['sets']) ?? 1,
        reps: _i(j['reps']),
        durationSec: _i(j['duration_sec']),
        targetLoad: _d(j['target_load']),
        targetRpe: _d(j['target_rpe']) ?? 6,
        restSec: _i(j['rest_sec']) ?? 60,
        notes: j['notes']?.toString(),
        substitutedFrom: _i(j['substituted_from']),
      );
}

class PlanSession {
  PlanSession({required this.id, required this.dayIndex, required this.title, required this.focus, required this.estMinutes, required this.exercises});

  final int id;
  final int dayIndex;
  final String title;
  final String focus;
  final int estMinutes;
  final List<PlanExercise> exercises;

  int get totalSets => exercises.fold(0, (t, e) => t + e.sets);

  factory PlanSession.fromJson(Map<String, dynamic> j) => PlanSession(
        id: _i(j['id']) ?? 0,
        dayIndex: _i(j['day_index']) ?? 0,
        title: (j['title'] ?? '').toString(),
        focus: (j['focus'] ?? '').toString(),
        estMinutes: _i(j['est_minutes']) ?? 40,
        exercises: _maps(j['exercises']).map(PlanExercise.fromJson).toList(),
      );
}

class Adaptation {
  Adaptation({required this.mode, required this.reasons, required this.needsProfessional, this.completion, this.avgRpe});

  final String mode;
  final List<String> reasons;
  final bool needsProfessional;
  final double? completion;
  final double? avgRpe;

  factory Adaptation.fromJson(Map<String, dynamic> j) {
    final stats = _map(j['stats']);
    return Adaptation(
      mode: (j['mode'] ?? '').toString(),
      reasons: _strings(j['reasons']),
      needsProfessional: j['needs_professional'] == true,
      completion: _d(stats['completion']),
      avgRpe: _d(stats['avgRpe']),
    );
  }
}

class Plan {
  Plan({
    required this.id,
    required this.weekStart,
    required this.version,
    required this.generatorVersion,
    required this.source,
    required this.warnings,
    required this.sessions,
    this.adaptation,
  });

  final int id;
  final String weekStart;
  final int version;
  final String generatorVersion;
  final String source;
  final List<String> warnings;
  final List<PlanSession> sessions;
  final Adaptation? adaptation;

  factory Plan.fromJson(Map<String, dynamic> j) => Plan(
        id: _i(j['id']) ?? 0,
        weekStart: (j['week_start'] ?? '').toString(),
        version: _i(j['version']) ?? 1,
        generatorVersion: (j['generator_version'] ?? '').toString(),
        source: (j['source'] ?? 'generated').toString(),
        warnings: _strings(j['warnings']),
        sessions: _maps(j['sessions']).map(PlanSession.fromJson).toList(),
        adaptation: j['adaptation'] is Map ? Adaptation.fromJson(_map(j['adaptation'])) : null,
      );
}

class SetEntry {
  SetEntry({required this.exerciseId, required this.setNumber, this.exerciseName, this.reps, this.load, this.durationSec});

  final int exerciseId;
  final String? exerciseName;
  final int setNumber;
  final int? reps;
  final double? load;
  final int? durationSec;

  factory SetEntry.fromJson(Map<String, dynamic> j) => SetEntry(
        exerciseId: _i(j['exercise_id']) ?? 0,
        exerciseName: j['exercise_name']?.toString(),
        setNumber: _i(j['set_number']) ?? 1,
        reps: _i(j['reps']),
        load: _d(j['load']),
        durationSec: _i(j['duration_sec']),
      );
}

class Workout {
  Workout({required this.id, required this.date, required this.rpe, required this.painFlag, required this.sets, this.sessionId, this.notes, this.durationMin});

  final int id;
  final int? sessionId;
  final String date;
  final double rpe;
  final bool painFlag;
  final String? notes;
  final int? durationMin;
  final List<SetEntry> sets;

  factory Workout.fromJson(Map<String, dynamic> j) => Workout(
        id: _i(j['id']) ?? 0,
        sessionId: _i(j['session_id']),
        date: (j['date'] ?? '').toString(),
        rpe: _d(j['rpe']) ?? 0,
        painFlag: j['pain_flag'] == true,
        notes: j['notes']?.toString(),
        durationMin: _i(j['duration_min']),
        sets: _maps(j['sets']).map(SetEntry.fromJson).toList(),
      );
}

class WorkoutResult {
  WorkoutResult({required this.workout, required this.personalBests, this.advice});

  final Workout workout;
  final List<Map<String, dynamic>> personalBests;
  final String? advice;

  factory WorkoutResult.fromJson(Map<String, dynamic> j) => WorkoutResult(
        workout: Workout.fromJson(_map(j['workout'])),
        personalBests: _maps(j['personal_bests']),
        advice: j['advice']?.toString(),
      );
}

class WeekStat {
  WeekStat({required this.weekStart, required this.sessions, required this.planned, required this.consistency, required this.totalSets, required this.tonnage, required this.painEvents, this.avgRpe});

  final String weekStart;
  final int sessions;
  final int planned;
  final double consistency;
  final int totalSets;
  final int tonnage;
  final double? avgRpe;
  final int painEvents;

  factory WeekStat.fromJson(Map<String, dynamic> j) => WeekStat(
        weekStart: (j['week_start'] ?? '').toString(),
        sessions: _i(j['sessions']) ?? 0,
        planned: _i(j['planned_sessions']) ?? 0,
        consistency: _d(j['consistency']) ?? 0,
        totalSets: _i(j['total_sets']) ?? 0,
        tonnage: _i(j['tonnage']) ?? 0,
        avgRpe: _d(j['avg_rpe']),
        painEvents: _i(j['pain_events']) ?? 0,
      );
}

class StrengthSeries {
  StrengthSeries({required this.exerciseId, required this.name, required this.values, required this.dates});

  final int exerciseId;
  final String name;
  final List<double> values;
  final List<String> dates;

  factory StrengthSeries.fromJson(Map<String, dynamic> j) {
    final pts = _maps(j['points']);
    return StrengthSeries(
      exerciseId: _i(j['exercise_id']) ?? 0,
      name: (j['name'] ?? '').toString(),
      values: pts.map((p) => _d(p['e1rm']) ?? 0).toList(),
      dates: pts.map((p) => (p['date'] ?? '').toString()).toList(),
    );
  }
}

class PersonalBest {
  PersonalBest({required this.name, required this.type, required this.value, required this.unit, required this.date, this.reps});

  final String name;
  final String type;
  final double value;
  final String unit;
  final String date;
  final int? reps;

  factory PersonalBest.fromJson(Map<String, dynamic> j) => PersonalBest(
        name: (j['name'] ?? '').toString(),
        type: (j['type'] ?? '').toString(),
        value: _d(j['value']) ?? 0,
        unit: (j['unit'] ?? '').toString(),
        date: (j['date'] ?? '').toString(),
        reps: _i(j['reps']),
      );
}

class Summary {
  Summary({required this.weekly, required this.strength, required this.bests, required this.consistency4w, required this.streakWeeks, required this.totalWorkouts, required this.painEvents4w, this.lastWorkout});

  final List<WeekStat> weekly;
  final List<StrengthSeries> strength;
  final List<PersonalBest> bests;
  final double consistency4w;
  final int streakWeeks;
  final int totalWorkouts;
  final int painEvents4w;
  final String? lastWorkout;

  factory Summary.fromJson(Map<String, dynamic> j) => Summary(
        weekly: _maps(j['weekly']).map(WeekStat.fromJson).toList(),
        strength: _maps(j['strength']).map(StrengthSeries.fromJson).toList(),
        bests: _maps(j['personal_bests']).map(PersonalBest.fromJson).toList(),
        consistency4w: _d(j['consistency_4w']) ?? 0,
        streakWeeks: _i(j['streak_weeks']) ?? 0,
        totalWorkouts: _i(j['total_workouts']) ?? 0,
        painEvents4w: _i(j['pain_events_4w']) ?? 0,
        lastWorkout: j['last_workout']?.toString(),
      );
}

class CoachAthlete {
  CoachAthlete({required this.athleteId, required this.email, required this.status, this.sport, this.goal, this.consistency4w, this.lastWorkout, this.painEvents4w, this.streakWeeks});

  final int athleteId;
  final String email;
  final String status;
  final String? sport;
  final String? goal;
  final double? consistency4w;
  final String? lastWorkout;
  final int? painEvents4w;
  final int? streakWeeks;

  bool get accepted => status == 'accepted';

  factory CoachAthlete.fromJson(Map<String, dynamic> j) => CoachAthlete(
        athleteId: _i(j['athlete_id']) ?? 0,
        email: (j['email'] ?? '').toString(),
        status: (j['status'] ?? 'pending').toString(),
        sport: j['sport']?.toString(),
        goal: j['goal']?.toString(),
        consistency4w: _d(j['consistency_4w']),
        lastWorkout: j['last_workout']?.toString(),
        painEvents4w: _i(j['pain_events_4w']),
        streakWeeks: _i(j['streak_weeks']),
      );
}

class CoachAthleteDetail {
  CoachAthleteDetail({required this.email, required this.profile, required this.ability, required this.equipment, required this.summary, required this.recent, this.plan});

  final String email;
  final AthleteInfo? profile;
  final AbilityInfo? ability;
  final List<EquipmentItem> equipment;
  final Summary summary;
  final List<Workout> recent;
  final Plan? plan;

  factory CoachAthleteDetail.fromJson(Map<String, dynamic> j) {
    final a = _map(j['athlete']);
    return CoachAthleteDetail(
      email: (a['email'] ?? '').toString(),
      profile: a['profile'] is Map ? AthleteInfo.fromJson(_map(a['profile'])) : null,
      ability: a['ability'] is Map ? AbilityInfo.fromJson(_map(a['ability'])) : null,
      equipment: _maps(a['equipment']).map(EquipmentItem.fromJson).toList(),
      summary: Summary.fromJson(_map(j['summary'])),
      recent: _maps(j['recent_workouts']).map(Workout.fromJson).toList(),
      plan: j['plan'] is Map ? Plan.fromJson(_map(j['plan'])) : null,
    );
  }
}

class CoachLink {
  CoachLink({required this.id, required this.coachEmail, required this.status});

  final int id;
  final String coachEmail;
  final String status;

  factory CoachLink.fromJson(Map<String, dynamic> j) => CoachLink(
        id: _i(j['id']) ?? 0,
        coachEmail: (j['coach_email'] ?? '').toString(),
        status: (j['status'] ?? 'pending').toString(),
      );
}
