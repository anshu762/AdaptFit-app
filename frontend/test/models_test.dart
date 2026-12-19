import 'package:flutter_test/flutter_test.dart';
import 'package:adaptfit/core/models.dart';

void main() {
  group('Plan parsing', () {
    final json = {
      'id': 7,
      'week_start': '2026-12-14',
      'version': 2,
      'generator_version': '1.0.0',
      'source': 'adapted',
      'warnings': ['limited_exercise_options'],
      'adaptation': {
        'mode': 'hold_pain',
        'reasons': ['Please speak with a professional.'],
        'needs_professional': true,
        'stats': {'completion': 0.75, 'avgRpe': 6.5},
      },
      'sessions': [
        {
          'id': 11,
          'day_index': 0,
          'title': 'Upper body: push focus',
          'focus': 'UPPER_PUSH',
          'est_minutes': 42,
          'exercises': [
            {
              'id': 101,
              'exercise_id': 3,
              'name': 'Cable Chest Press',
              'pattern': 'push_horizontal',
              'mode': 'reps',
              'instructions': 'Press.',
              'sets': 3,
              'reps': 8,
              'duration_sec': null,
              'target_load': '12.5',
              'target_rpe': '7',
              'rest_sec': 90,
            },
            {
              'id': 102,
              'exercise_id': 9,
              'name': 'Battle Rope Waves',
              'pattern': 'conditioning',
              'mode': 'time',
              'instructions': 'Wave.',
              'sets': 2,
              'reps': null,
              'duration_sec': 30,
              'target_load': null,
              'target_rpe': 7,
              'rest_sec': 60,
            },
          ],
        },
      ],
    };

    test('parses sessions, exercises and adaptation', () {
      final plan = Plan.fromJson(json);
      expect(plan.version, 2);
      expect(plan.source, 'adapted');
      expect(plan.warnings, ['limited_exercise_options']);
      expect(plan.adaptation!.needsProfessional, isTrue);
      expect(plan.adaptation!.completion, 0.75);
      final s = plan.sessions.single;
      expect(s.totalSets, 5);
      expect(s.exercises.first.targetLoad, 12.5); // numeric strings from the API are handled
      expect(s.exercises.first.targetRpe, 7.0);
      expect(s.exercises.last.isTimed, isTrue);
      expect(s.exercises.last.durationSec, 30);
    });

    test('tolerates missing fields without throwing', () {
      final plan = Plan.fromJson({'id': 1});
      expect(plan.sessions, isEmpty);
      expect(plan.adaptation, isNull);
      expect(plan.version, 1);
    });
  });

  group('Exercise parsing', () {
    test('reads eligibility reasons', () {
      final e = Exercise.fromJson({
        'id': 5,
        'slug': 'barbell-bench-press',
        'name': 'Barbell Bench Press',
        'body_region': 'chest',
        'pattern': 'push_horizontal',
        'mode': 'reps',
        'difficulty': 3,
        'instructions': 'Use a spotter.',
        'equipment_needed': ['barbell', 'bench'],
        'abilities_required': {'upper_push': 2},
        'joints_loaded': ['shoulder'],
        'sport_tags': ['general_fitness'],
        'coach_reviewed': false,
        'eligible': false,
        'reasons': [
          {'code': 'equipment:barbell', 'text': 'Needs equipment you have not selected: Barbell and plates.'}
        ],
      });
      expect(e.eligible, isFalse);
      expect(e.reasons.single.code, 'equipment:barbell');
      expect(e.abilitiesRequired['upper_push'], 2);
      expect(e.coachReviewed, isFalse);
    });

    test('defaults to eligible when the API omits the flag', () {
      expect(Exercise.fromJson({'id': 1, 'name': 'x'}).eligible, isTrue);
    });
  });

  group('Summary parsing', () {
    test('maps weekly stats, strength series and bests', () {
      final s = Summary.fromJson({
        'weekly': [
          {'week_start': '2026-12-14', 'sessions': 2, 'planned_sessions': 3, 'consistency': 0.67, 'total_sets': 18, 'tonnage': 640, 'avg_rpe': 6.5, 'pain_events': 1}
        ],
        'strength': [
          {
            'exercise_id': 1,
            'name': 'Press',
            'points': [
              {'date': '2026-12-07', 'e1rm': 25.3},
              {'date': '2026-12-14', 'e1rm': 27.1}
            ]
          }
        ],
        'personal_bests': [
          {'exercise_id': 1, 'name': 'Press', 'type': 'load', 'value': 22.5, 'unit': 'kg', 'reps': 8, 'date': '2026-12-14'}
        ],
        'consistency_4w': 0.5,
        'streak_weeks': 2,
        'total_workouts': 5,
        'pain_events_4w': 1,
        'last_workout': '2026-12-14',
      });
      expect(s.weekly.single.totalSets, 18);
      expect(s.weekly.single.avgRpe, 6.5);
      expect(s.strength.single.values, [25.3, 27.1]);
      expect(s.bests.single.value, 22.5);
      expect(s.streakWeeks, 2);
      expect(s.lastWorkout, '2026-12-14');
    });
  });

  group('Profile parsing', () {
    test('ability and equipment', () {
      final p = ProfileData.fromJson({
        'athlete': {'sport': 'wheelchair_basketball', 'goal': 'strength', 'experience': 'beginner', 'days_per_week': 3, 'session_minutes': 45},
        'ability': {
          'mobility_type': 'wheelchair_user',
          'limitations': {'upper_push': 3, 'lower_body': 0},
          'pain_areas': ['wrist'],
          'excluded_exercise_ids': [4, 9]
        },
        'equipment': [
          {'id': 1, 'slug': 'resistance_bands', 'name': 'Resistance bands', 'is_custom': false}
        ],
      });
      expect(p.athlete!.daysPerWeek, 3);
      expect(p.ability!.limitations['lower_body'], 0);
      expect(p.ability!.excludedIds, [4, 9]);
      expect(p.equipment.single.slug, 'resistance_bands');
    });

    test('null sections stay null', () {
      final p = ProfileData.fromJson({'athlete': null, 'ability': null, 'equipment': []});
      expect(p.athlete, isNull);
      expect(p.ability, isNull);
    });
  });
}
