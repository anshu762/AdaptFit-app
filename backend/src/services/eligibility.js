const { EXPERIENCE_MAX_DIFFICULTY, ABILITIES } = require('../data/options');

const abilityLabel = Object.fromEntries(ABILITIES.map((a) => [a.id, a.label.toLowerCase()]));
const LEVEL_WORDS = ['none', 'limited', 'moderate', 'full'];

/**
 * Safety-critical: decides whether one exercise may ever appear for one athlete.
 * Every rule is a hard filter. The plan generator and the library both call this.
 *
 * ctx = { abilities: {key: 0-3}, painAreas: string[], excludedIds: Set<number>,
 *         equipment: Set<string> (slugs), experience: string, equipmentNames?: {slug: name} }
 */
function evaluateExercise(ex, ctx) {
  const reasons = [];

  if (ctx.excludedIds && ctx.excludedIds.has(ex.id)) {
    reasons.push({ code: 'excluded_by_you', text: 'You excluded this exercise.' });
  }

  for (const [key, min] of Object.entries(ex.abilities_required || {})) {
    const have = Number((ctx.abilities || {})[key] ?? 0);
    if (have < min) {
      reasons.push({
        code: `ability:${key}`,
        text: `Needs ${LEVEL_WORDS[min]} or better ${abilityLabel[key] || key}.`,
      });
    }
  }

  for (const slug of ex.equipment_needed || []) {
    if (!ctx.equipment || !ctx.equipment.has(slug)) {
      const name = (ctx.equipmentNames && ctx.equipmentNames[slug]) || slug.replace(/_/g, ' ');
      reasons.push({ code: `equipment:${slug}`, text: `Needs equipment you have not selected: ${name}.` });
    }
  }

  const pain = new Set(ctx.painAreas || []);
  for (const joint of ex.joints_loaded || []) {
    if (pain.has(joint)) {
      reasons.push({ code: `pain:${joint}`, text: `Loads your ${joint.replace('_', ' ')}, which you marked as painful.` });
    }
  }

  const maxD = EXPERIENCE_MAX_DIFFICULTY[ctx.experience] ?? 1;
  if (ex.difficulty > maxD) {
    reasons.push({ code: 'too_advanced', text: 'Too advanced for your current experience level.' });
  }

  return { eligible: reasons.length === 0, reasons };
}

module.exports = { evaluateExercise };
