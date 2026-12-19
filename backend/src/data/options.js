/** Single source of truth for enumerations. The mobile app fetches these from GET /api/meta/options. */

const SPORTS = [
  { id: 'wheelchair_basketball', label: 'Wheelchair basketball', coachReviewed: false },
  { id: 'general_fitness', label: 'General fitness (any sport)', coachReviewed: false },
];

const GOALS = [
  { id: 'strength', label: 'Get stronger', hint: 'Heavier, lower-rep work' },
  { id: 'power', label: 'Build power', hint: 'Explosive throws and pushes' },
  { id: 'endurance', label: 'Improve endurance', hint: 'Conditioning and stamina' },
  { id: 'muscle_gain', label: 'Build muscle', hint: 'Moderate reps, steady volume' },
  { id: 'general_fitness', label: 'General fitness', hint: 'A balanced mix' },
  { id: 'mobility', label: 'Mobility and recovery', hint: 'Gentle, joint-friendly work' },
];

const EXPERIENCE = [
  { id: 'beginner', label: 'Beginner', hint: 'New or returning to training' },
  { id: 'intermediate', label: 'Intermediate', hint: 'Training regularly for 6+ months' },
  { id: 'advanced', label: 'Advanced', hint: 'Years of structured training' },
];

const MOBILITY_TYPES = [
  { id: 'wheelchair_user', label: 'Wheelchair user' },
  { id: 'ambulatory_with_aid', label: 'Walk with an aid (crutches, cane, walker)' },
  { id: 'lower_limb_amputee', label: 'Lower-limb difference or prosthesis' },
  { id: 'upper_limb_difference', label: 'Upper-limb difference or prosthesis' },
  { id: 'visual_impairment', label: 'Visual impairment' },
  { id: 'other', label: 'Other or prefer to describe myself' },
];

/** Functional range keys, each rated 0 (none) to 3 (full). */
const ABILITIES = [
  { id: 'upper_push', label: 'Pushing strength (arms, chest)' },
  { id: 'upper_pull', label: 'Pulling strength (arms, back)' },
  { id: 'grip', label: 'Grip' },
  { id: 'overhead', label: 'Overhead shoulder range' },
  { id: 'trunk', label: 'Trunk control' },
  { id: 'lower_body', label: 'Lower-body function' },
  { id: 'balance', label: 'Standing balance' },
];

const ABILITY_LEVELS = [
  { id: 0, label: 'None' },
  { id: 1, label: 'Limited' },
  { id: 2, label: 'Moderate' },
  { id: 3, label: 'Full' },
];

const PAIN_AREAS = [
  { id: 'shoulder', label: 'Shoulder' },
  { id: 'elbow', label: 'Elbow' },
  { id: 'wrist', label: 'Wrist' },
  { id: 'neck', label: 'Neck' },
  { id: 'upper_back', label: 'Upper back' },
  { id: 'lower_back', label: 'Lower back' },
  { id: 'hip', label: 'Hip' },
  { id: 'knee', label: 'Knee' },
  { id: 'ankle', label: 'Ankle' },
];

const BODY_REGIONS = ['chest', 'back', 'shoulders', 'arms', 'core', 'legs', 'full_body', 'mobility'];

const PATTERNS = [
  'push_horizontal', 'push_vertical', 'pull_horizontal', 'pull_vertical', 'shoulder_health', 'accessory',
  'grip', 'core_anti_rotation', 'core_rotation', 'core_anti_extension', 'trunk_stability', 'hinge',
  'lower_push', 'power_throw', 'conditioning', 'mobility',
];

const EXPERIENCE_MAX_DIFFICULTY = { beginner: 1, intermediate: 2, advanced: 3 };

module.exports = {
  SPORTS, GOALS, EXPERIENCE, MOBILITY_TYPES, ABILITIES, ABILITY_LEVELS, PAIN_AREAS,
  BODY_REGIONS, PATTERNS, EXPERIENCE_MAX_DIFFICULTY,
};
