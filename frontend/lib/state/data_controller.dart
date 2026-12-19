import 'package:flutter/foundation.dart' hide Summary;

import '../core/api_client.dart';
import '../core/models.dart';

/// Holds everything the signed-in athlete (or coach) sees, and every API call that changes it.
/// Loaders store an error string instead of throwing so screens can show a retry state.
class DataController extends ChangeNotifier {
  DataController(this.api);

  final ApiClient api;

  Options? options;
  ProfileData? profile;
  List<EquipmentItem> catalogue = [];
  List<Exercise> exercises = [];
  Plan? plan;
  bool planLoaded = false;
  List<Workout> workouts = [];
  Summary? summary;
  List<CoachAthlete> athletes = [];
  List<CoachLink> links = [];

  bool loadingPlan = false;
  bool loadingLibrary = false;
  bool loadingProgress = false;
  bool loadingCoach = false;
  String? planError;
  String? libraryError;
  String? progressError;
  String? coachError;

  void reset() {
    options = null;
    profile = null;
    catalogue = [];
    exercises = [];
    plan = null;
    planLoaded = false;
    workouts = [];
    summary = null;
    athletes = [];
    links = [];
    planError = libraryError = progressError = coachError = null;
    notifyListeners();
  }

  String _msg(Object e) => e is ApiException ? e.message : 'Something went wrong. Please try again.';

  // ---- Options & profile -------------------------------------------------

  Future<void> loadOptions() async {
    try {
      final res = await api.get('/meta/options');
      options = Options.fromJson(Map<String, dynamic>.from(res as Map));
      notifyListeners();
    } catch (_) {
      // The caller screens handle a missing options object with a retry button.
    }
  }

  Future<void> loadProfile() async {
    final res = await api.get('/profile');
    profile = ProfileData.fromJson(Map<String, dynamic>.from(res as Map));
    notifyListeners();
  }

  Future<void> loadCatalogue() async {
    final res = await api.get('/equipment');
    catalogue = (res['equipment'] as List)
        .map((e) => EquipmentItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    notifyListeners();
  }

  Future<EquipmentItem> addCustomEquipment(String name, String? worksLike) async {
    final res = await api.post('/equipment', {'name': name, 'works_like': worksLike});
    final item = EquipmentItem.fromJson(Map<String, dynamic>.from(res['equipment'] as Map));
    await loadCatalogue();
    return item;
  }

  Future<void> saveAthlete(Map<String, dynamic> body) async {
    await api.put('/profile/athlete', body);
    await loadProfile();
  }

  Future<void> saveAbility(Map<String, dynamic> body) async {
    await api.put('/profile/ability', body);
    await loadProfile();
    await loadExercises(force: true);
  }

  Future<void> saveEquipment(List<int> ids) async {
    await api.put('/profile/equipment', {'equipment_ids': ids});
    await loadProfile();
    await loadExercises(force: true);
  }

  // ---- Exercises -----------------------------------------------------------

  Future<void> loadExercises({bool force = false}) async {
    if (loadingLibrary) return;
    if (!force && exercises.isNotEmpty) return;
    loadingLibrary = true;
    libraryError = null;
    notifyListeners();
    try {
      final res = await api.get('/exercises', query: {'limit': '100'});
      exercises = (res['exercises'] as List)
          .map((e) => Exercise.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (e) {
      libraryError = _msg(e);
    }
    loadingLibrary = false;
    notifyListeners();
  }

  Exercise? exerciseById(int id) {
    for (final e in exercises) {
      if (e.id == id) return e;
    }
    return null;
  }

  // ---- Plans ---------------------------------------------------------------

  Future<void> loadPlan() async {
    loadingPlan = true;
    planError = null;
    notifyListeners();
    try {
      final res = await api.get('/plans/current');
      plan = res['plan'] is Map ? Plan.fromJson(Map<String, dynamic>.from(res['plan'] as Map)) : null;
      planLoaded = true;
    } catch (e) {
      planError = _msg(e);
    }
    loadingPlan = false;
    notifyListeners();
  }

  Future<Plan> generatePlan() async {
    final res = await api.post('/plans/generate', {});
    plan = Plan.fromJson(Map<String, dynamic>.from(res['plan'] as Map));
    planLoaded = true;
    notifyListeners();
    return plan!;
  }

  Future<Plan> adaptPlan() async {
    final res = await api.post('/plans/adapt', {});
    plan = Plan.fromJson(Map<String, dynamic>.from(res['plan'] as Map));
    notifyListeners();
    return plan!;
  }

  Future<List<Map<String, dynamic>>> listPlans() async {
    final res = await api.get('/plans');
    return (res['plans'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<Plan> fetchPlan(int id) async {
    final res = await api.get('/plans/$id');
    return Plan.fromJson(Map<String, dynamic>.from(res['plan'] as Map));
  }

  Future<List<Exercise>> alternatives(int planId, int planExerciseId) async {
    final res = await api.get('/plans/$planId/exercises/$planExerciseId/alternatives');
    return (res['alternatives'] as List)
        .map((e) => Exercise.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> substitute(int planId, int planExerciseId, int exerciseId) async {
    final res = await api.post('/plans/$planId/exercises/$planExerciseId/substitute', {'exercise_id': exerciseId});
    plan = Plan.fromJson(Map<String, dynamic>.from(res['plan'] as Map));
    notifyListeners();
  }

  // ---- Workouts & progress ---------------------------------------------------

  Future<WorkoutResult> submitWorkout(Map<String, dynamic> body) async {
    final res = await api.post('/workouts', body);
    final result = WorkoutResult.fromJson(Map<String, dynamic>.from(res as Map));
    // Refresh dependent data in the background; the caller shows the result right away.
    loadWorkouts();
    loadSummary();
    return result;
  }

  Future<void> loadWorkouts() async {
    try {
      final res = await api.get('/workouts', query: {'limit': '100'});
      workouts = (res['workouts'] as List)
          .map((e) => Workout.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> deleteWorkout(int id) async {
    await api.delete('/workouts/$id');
    workouts = workouts.where((w) => w.id != id).toList();
    notifyListeners();
    loadSummary();
  }

  Future<void> loadSummary() async {
    loadingProgress = true;
    progressError = null;
    notifyListeners();
    try {
      final res = await api.get('/analytics/summary', query: {'weeks': '8'});
      summary = Summary.fromJson(Map<String, dynamic>.from(res as Map));
    } catch (e) {
      progressError = _msg(e);
    }
    loadingProgress = false;
    notifyListeners();
  }

  Set<int> get loggedSessionIds =>
      workouts.where((w) => w.sessionId != null).map((w) => w.sessionId!).toSet();

  // ---- Athlete side of coach links ---------------------------------------------

  Future<void> loadMyCoachLinks() async {
    try {
      final res = await api.get('/me/coach-links');
      links = (res['links'] as List)
          .map((e) => CoachLink.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> respondToLink(int id, bool accept) async {
    await api.post('/me/coach-links/$id/respond', {'accept': accept});
    await loadMyCoachLinks();
  }

  Future<void> revokeLink(int id) async {
    await api.delete('/me/coach-links/$id');
    await loadMyCoachLinks();
  }

  Future<Map<String, dynamic>> exportData() async {
    final res = await api.get('/me/export');
    return Map<String, dynamic>.from(res as Map);
  }

  // ---- Coach ---------------------------------------------------------------------

  Future<void> loadCoachAthletes() async {
    loadingCoach = true;
    coachError = null;
    notifyListeners();
    try {
      final res = await api.get('/coach/athletes');
      athletes = (res['athletes'] as List)
          .map((e) => CoachAthlete.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (e) {
      coachError = _msg(e);
    }
    loadingCoach = false;
    notifyListeners();
  }

  Future<String> inviteAthlete(String email) async {
    final res = await api.post('/coach/link', {'athlete_email': email.trim()});
    await loadCoachAthletes();
    return (res['message'] ?? 'Request sent.').toString();
  }

  Future<CoachAthleteDetail> coachAthlete(int id) async {
    final res = await api.get('/coach/athletes/$id');
    return CoachAthleteDetail.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<void> unlinkAthlete(int id) async {
    await api.delete('/coach/athletes/$id');
    await loadCoachAthletes();
  }

  /// Loads everything an athlete needs after sign-in, in parallel.
  Future<void> loadAthleteHome() async {
    await Future.wait<void>([
      loadOptions(),
      loadProfile().catchError((_) {}),
      loadCatalogue().catchError((_) {}),
      loadPlan(),
      loadExercises(),
      loadWorkouts(),
      loadSummary(),
      loadMyCoachLinks(),
    ]);
  }
}
