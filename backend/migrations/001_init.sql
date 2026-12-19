-- AdaptFit schema v1. Dates are stored as ISO text (YYYY-MM-DD) to avoid timezone drift.

CREATE TABLE users (
  id SERIAL PRIMARY KEY,
  email TEXT NOT NULL UNIQUE,
  password_hash TEXT NOT NULL,
  role TEXT NOT NULL DEFAULT 'athlete' CHECK (role IN ('athlete', 'coach')),
  reset_token_hash TEXT,
  reset_expires TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Explicit, versioned consent records (DPDP Act 2023: clear consent for health data).
CREATE TABLE consents (
  id SERIAL PRIMARY KEY,
  user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  type TEXT NOT NULL,
  version TEXT NOT NULL,
  granted BOOLEAN NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_consents_user ON consents(user_id);

CREATE TABLE athlete_profiles (
  user_id INTEGER PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  sport TEXT NOT NULL,
  goal TEXT NOT NULL,
  experience TEXT NOT NULL,
  days_per_week INTEGER NOT NULL,
  session_minutes INTEGER NOT NULL DEFAULT 45,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE ability_profiles (
  user_id INTEGER PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  mobility_type TEXT NOT NULL DEFAULT 'other',
  limitations JSONB NOT NULL DEFAULT '{}',
  pain_areas JSONB NOT NULL DEFAULT '[]',
  excluded_exercise_ids JSONB NOT NULL DEFAULT '[]',
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE equipment (
  id SERIAL PRIMARY KEY,
  slug TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  is_custom BOOLEAN NOT NULL DEFAULT false,
  created_by INTEGER REFERENCES users(id) ON DELETE CASCADE,
  equivalent_slug TEXT
);

CREATE TABLE user_equipment (
  user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  equipment_id INTEGER NOT NULL REFERENCES equipment(id) ON DELETE CASCADE,
  PRIMARY KEY (user_id, equipment_id)
);

CREATE TABLE exercises (
  id SERIAL PRIMARY KEY,
  slug TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  sport_tags JSONB NOT NULL DEFAULT '[]',
  equipment_needed JSONB NOT NULL DEFAULT '[]',
  abilities_required JSONB NOT NULL DEFAULT '{}',
  body_region TEXT NOT NULL,
  joints_loaded JSONB NOT NULL DEFAULT '[]',
  pattern TEXT NOT NULL,
  mode TEXT NOT NULL DEFAULT 'reps',
  difficulty INTEGER NOT NULL DEFAULT 1,
  default_duration_sec INTEGER,
  instructions TEXT NOT NULL,
  coach_reviewed BOOLEAN NOT NULL DEFAULT false,
  active BOOLEAN NOT NULL DEFAULT true
);

-- A plan is immutable history: regeneration inserts a new (week_start, version).
CREATE TABLE plans (
  id SERIAL PRIMARY KEY,
  user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  week_start TEXT NOT NULL,
  version INTEGER NOT NULL DEFAULT 1,
  generator_version TEXT NOT NULL,
  goal TEXT NOT NULL,
  source TEXT NOT NULL DEFAULT 'generated',
  warnings JSONB NOT NULL DEFAULT '[]',
  adaptation JSONB,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (user_id, week_start, version)
);
CREATE INDEX idx_plans_user ON plans(user_id, week_start);

CREATE TABLE planned_sessions (
  id SERIAL PRIMARY KEY,
  plan_id INTEGER NOT NULL REFERENCES plans(id) ON DELETE CASCADE,
  day_index INTEGER NOT NULL,
  title TEXT NOT NULL,
  focus TEXT NOT NULL,
  est_minutes INTEGER NOT NULL DEFAULT 45
);
CREATE INDEX idx_sessions_plan ON planned_sessions(plan_id);

CREATE TABLE planned_exercises (
  id SERIAL PRIMARY KEY,
  session_id INTEGER NOT NULL REFERENCES planned_sessions(id) ON DELETE CASCADE,
  exercise_id INTEGER NOT NULL REFERENCES exercises(id),
  position INTEGER NOT NULL,
  sets INTEGER NOT NULL,
  reps INTEGER,
  duration_sec INTEGER,
  target_load NUMERIC,
  target_rpe NUMERIC NOT NULL,
  rest_sec INTEGER NOT NULL DEFAULT 60,
  substituted_from INTEGER,
  notes TEXT
);
CREATE INDEX idx_pe_session ON planned_exercises(session_id);

CREATE TABLE workout_logs (
  id SERIAL PRIMARY KEY,
  user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  session_id INTEGER REFERENCES planned_sessions(id) ON DELETE SET NULL,
  date TEXT NOT NULL,
  rpe NUMERIC NOT NULL,
  pain_flag BOOLEAN NOT NULL DEFAULT false,
  notes TEXT,
  duration_min INTEGER,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_logs_user_date ON workout_logs(user_id, date);

CREATE TABLE set_logs (
  id SERIAL PRIMARY KEY,
  workout_log_id INTEGER NOT NULL REFERENCES workout_logs(id) ON DELETE CASCADE,
  exercise_id INTEGER NOT NULL REFERENCES exercises(id),
  planned_exercise_id INTEGER,
  set_number INTEGER NOT NULL,
  reps INTEGER,
  load NUMERIC,
  duration_sec INTEGER
);
CREATE INDEX idx_sets_log ON set_logs(workout_log_id);

CREATE TABLE coach_links (
  id SERIAL PRIMARY KEY,
  coach_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  athlete_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  status TEXT NOT NULL DEFAULT 'pending',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (coach_id, athlete_id)
);
CREATE INDEX idx_coach_links_athlete ON coach_links(athlete_id);
