-- ENUMS
CREATE TYPE user_role AS ENUM (
  'user',
  'admin',
  'delegate',
  'superuser'
);

CREATE TYPE competition_status AS ENUM (
  'proposed',
  'rejected',
  'published'
);

CREATE TYPE event_type AS ENUM (
  '333',
  '222',
  '444',
  '555',
  '666',
  '777',
  '333bf',
  '333fm',
  '333oh',
  'clock',
  'minx',
  'pyram',
  'skewb',
  'sq1',
  '444bf',
  '555bf',
  '333mbf',
  'fto',
  '333ft',
  'magic',
  'mmagic',
  '333mbo'
);

CREATE TYPE registration_status AS ENUM (
  'pending',
  'accepted',
  'waiting',
  'cancelled',
  'rejected'
);

CREATE TYPE round_format AS ENUM (
  'bo1',
  'bo2',
  'bo3',
  'mo3',
  'ao5',
  'bo5',
  'h2h'
);

CREATE TYPE placement AS ENUM (
  'champion',
  'first_runner_up',
  'second_runner_up'
);

CREATE TYPE record_type AS ENUM (
  'single',
  'average'
);

CREATE TYPE competition_role AS ENUM (
  'delegate',
  'main_organizer',
  'co_organizer',
  'scoretaker'
);

CREATE TYPE prediction_status AS ENUM (
  'pending',
  'correct',
  'podium',
  'incorrect'
);

-- USER TABLE
CREATE TABLE users (
  user_id INT PRIMARY KEY,
  role user_role NOT NULL DEFAULT 'user'
);

-- COMPETITOR TABLE
CREATE TABLE competitors (
  competitor_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id INT NOT NULL UNIQUE REFERENCES users(user_id),
  wca_id VARCHAR(10),
  name TEXT NOT NULL,
  region VARCHAR(2) NOT NULL
);

CREATE TABLE sessions (
  token_hash CHAR(64) PRIMARY KEY, -- sha256(cookie token)
  user_id INT NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
  wca_access_token TEXT NOT NULL,
  wca_refresh_token TEXT NOT NULL,
  wca_expires_at TIMESTAMPTZ NOT NULL,
  expires_at TIMESTAMPTZ NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_sessions_user_id ON sessions(user_id);

-- COMPETITION PROPOSAL TABLE
CREATE TABLE competition_proposals (
  proposal_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  proposed_by_user_id INT NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
  planned_station_number INT NOT NULL CHECK (planned_station_number > 0),
  reason_of_main_event TEXT
);

-- PROPOSED BUDGET TABLE
CREATE TABLE proposed_budgets (
  proposal_id UUID NOT NULL REFERENCES competition_proposals(proposal_id) ON DELETE CASCADE,
  registration_fee INT NOT NULL DEFAULT 0 CHECK (registration_fee >= 0),
  sponsor INT NOT NULL DEFAULT 0 CHECK (sponsor >= 0),
  donation INT NOT NULL DEFAULT 0 CHECK (donation >= 0),
  venue_fee INT NOT NULL DEFAULT 0 CHECK (venue_fee >= 0),
  meal_fee INT NOT NULL DEFAULT 0 CHECK (meal_fee >= 0),
  printing_fee INT NOT NULL DEFAULT 0 CHECK (printing_fee >= 0),
  certificate_fee INT NOT NULL DEFAULT 0 CHECK (certificate_fee >= 0),
  name_tag_fee INT NOT NULL DEFAULT 0 CHECK (name_tag_fee >= 0),
  award_fee INT NOT NULL DEFAULT 0 CHECK (award_fee >= 0),
  delegate_expense INT NOT NULL DEFAULT 0 CHECK (delegate_expense >= 0),
  gift_fee INT NOT NULL DEFAULT 0 CHECK (gift_fee >= 0),
  wca_due_fee INT NOT NULL DEFAULT 0 CHECK (wca_due_fee >= 0),
  stripe_fee INT NOT NULL DEFAULT 0 CHECK (stripe_fee >= 0),
  equipment_charging_fee INT NOT NULL DEFAULT 0 CHECK (equipment_charging_fee >= 0),

  PRIMARY KEY (proposal_id)
);

-- COMPETITION TABLE
CREATE TABLE competitions (
  competition_id VARCHAR(32) PRIMARY KEY,
  proposal_id UUID UNIQUE REFERENCES competition_proposals(proposal_id) ON DELETE SET NULL,
  name VARCHAR(50) UNIQUE NOT NULL,
  short_name VARCHAR(45) UNIQUE,
  name_reason TEXT,
  description TEXT,
  country VARCHAR(2) NOT NULL DEFAULT 'TH',
  province VARCHAR(2),
  start_date DATE,
  end_date DATE,
  competitor_limit INT,
  status competition_status NOT NULL DEFAULT 'proposed',
  accepts_onsite BOOLEAN NOT NULL DEFAULT FALSE,
  currency VARCHAR(3) NOT NULL DEFAULT 'THB',
  registration_open_datetime TIMESTAMPTZ NOT NULL,
  registration_close_datetime TIMESTAMPTZ NOT NULL,
  registration_is_open BOOLEAN,
  registration_base_fee INT NOT NULL DEFAULT 0 CHECK (registration_base_fee >= 0),
  registration_per_event_fee INT NOT NULL DEFAULT 0 CHECK (registration_per_event_fee >= 0),
  refund_deadline TIMESTAMPTZ NOT NULL,
  refund_percentage INT DEFAULT 0 CHECK (refund_percentage >= 0),
  guest_entry_fee INT DEFAULT 0 CHECK (guest_entry_fee >= 0),
  is_wca_official BOOLEAN DEFAULT FALSE
);

-- COMPETITION EVENT TABLE
CREATE TABLE competition_events (
  competition_id VARCHAR(32) NOT NULL REFERENCES competitions(competition_id) ON DELETE CASCADE,
  event event_type NOT NULL,
  max_age INT NOT NULL DEFAULT 0 CHECK (max_age >= 0),

  PRIMARY KEY (competition_id, event)
);

-- COMPETITION ROUND TABLE
CREATE TABLE competition_rounds (
  competition_id VARCHAR(32) NOT NULL,
  event event_type NOT NULL,
  round_number INT NOT NULL CHECK (round_number > 0),
  time_limit INT NOT NULL,
  cutoff INT,
  proceed NUMERIC,
  format round_format NOT NULL,
  is_open BOOLEAN NOT NULL DEFAULT FALSE,
  is_dual_round BOOLEAN NOT NULL DEFAULT FALSE,

  PRIMARY KEY (competition_id, event, round_number),

  FOREIGN KEY (competition_id, event)
    REFERENCES competition_events (competition_id, event)
    ON DELETE CASCADE
);

-- COMPETITION REGISTRATION TABLE
CREATE TABLE competition_registrations (
  competition_id VARCHAR(32) NOT NULL REFERENCES competitions(competition_id) ON DELETE CASCADE,
  registration_number INT NOT NULL CHECK (registration_number > 0),
  competitor_id UUID NOT NULL REFERENCES competitors(competitor_id) ON DELETE RESTRICT,
  status registration_status NOT NULL DEFAULT 'pending',
  paid_amount INT NOT NULL DEFAULT 0 CHECK (paid_amount >= 0),
  guest_count INT NOT NULL DEFAULT 0 CHECK (guest_count >= 0),
  registered_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  PRIMARY KEY (competition_id, registration_number),
  CONSTRAINT unique_competition_competitor UNIQUE (competition_id, competitor_id)
);

-- COMPETITION REGISTRATION EVENT TABLE (M:N REGISTERS_IN)
CREATE TABLE competition_registrations_events (
  competition_id VARCHAR(32) NOT NULL,
  registration_number INT NOT NULL,
  event event_type NOT NULL,

  PRIMARY KEY (competition_id, registration_number, event),

  FOREIGN KEY (competition_id, registration_number)
    REFERENCES competition_registrations (competition_id, registration_number)
    ON DELETE CASCADE,

  FOREIGN KEY (competition_id, event)
    REFERENCES competition_events (competition_id, event)
    ON DELETE CASCADE
);

-- COMPETITION RESULT TABLE
CREATE TABLE competition_results (
  result_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  competition_id VARCHAR(32) NOT NULL,
  event event_type NOT NULL,
  round_number INT NOT NULL,
  registration_number INT NOT NULL,
  is_counted BOOLEAN NOT NULL DEFAULT TRUE,
  best INT,
  average INT,
  ranking INT CHECK (ranking > 0),

  FOREIGN KEY (competition_id, event, round_number)
    REFERENCES competition_rounds (competition_id, event, round_number)
    ON DELETE CASCADE,

  FOREIGN KEY (competition_id, registration_number, event)
    REFERENCES competition_registrations_events (competition_id, registration_number, event)
    ON DELETE CASCADE,

  CONSTRAINT unique_registration_round_result
    UNIQUE (competition_id, event, round_number, registration_number)
);

-- COMPETITION ATTEMPT TABLE
CREATE TABLE competition_attempts (
  result_id UUID NOT NULL REFERENCES competition_results(result_id) ON DELETE CASCADE,
  attempt_number INT NOT NULL CHECK (attempt_number BETWEEN 1 AND 5),
  value INT NOT NULL CHECK (value > 0 OR value IN (-1, -2)),

  PRIMARY KEY (result_id, attempt_number)
);

-- COMPETITION VENUE TABLE
CREATE TABLE competition_venues (
  venue_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  address TEXT NOT NULL,
  details TEXT NOT NULL,
  website TEXT,
  type TEXT,
  open_time TIME,
  close_time TIME,
  google_maps_url TEXT NOT NULL,
  estimated_space NUMERIC(10, 2) CHECK (estimated_space > 0),
  accessibility TEXT,
  photo_url TEXT
);

-- COMPETITION ROOM TABLE
CREATE TABLE competition_rooms (
  room_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  venue_id UUID NOT NULL REFERENCES competition_venues(venue_id) ON DELETE CASCADE,
  name TEXT NOT NULL,

  CONSTRAINT unique_venue_room_name UNIQUE (venue_id, name)
);

-- COMPETITION SCHEDULE ACTIVITY TABLE
CREATE TABLE competition_schedule_activities (
  activity_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  competition_id VARCHAR(32) NOT NULL REFERENCES competitions(competition_id) ON DELETE CASCADE,
  parent_activity_id UUID REFERENCES competition_schedule_activities(activity_id) ON DELETE CASCADE,
  room_id UUID NOT NULL REFERENCES competition_rooms(room_id) ON DELETE RESTRICT,
  event event_type,
  round_number INT,
  name TEXT NOT NULL,
  start_datetime TIMESTAMPTZ NOT NULL,
  end_datetime TIMESTAMPTZ NOT NULL,

  CONSTRAINT check_activity_time_range CHECK (end_datetime > start_datetime),
  CONSTRAINT check_activity_not_self_parent CHECK (parent_activity_id IS DISTINCT FROM activity_id),
  CONSTRAINT check_activity_round_pair
    CHECK ((event IS NULL) = (round_number IS NULL)), -- CODEX'S FIX: requires event and round number to be set or cleared together

  FOREIGN KEY (competition_id, event, round_number)
    REFERENCES competition_rounds (competition_id, event, round_number)
    ON DELETE SET NULL (event, round_number)
);

-- PREDICTION FORM TABLE
CREATE TABLE prediction_forms (
  prediction_form_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  competition_id VARCHAR(32) REFERENCES competitions(competition_id) ON DELETE SET NULL,
  name TEXT NOT NULL,
  open_time TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  close_time TIMESTAMPTZ NOT NULL,
  is_open BOOLEAN,
  is_thai_only BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- PREDICTION EVENT COMPETITOR TABLE
CREATE TABLE prediction_event_competitors (
  event_competitor_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  prediction_form_id UUID NOT NULL REFERENCES prediction_forms(prediction_form_id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  wca_id VARCHAR(10),
  country_iso2 VARCHAR(2) NOT NULL,
  event event_type NOT NULL,
  psych_sheet_rank INT NOT NULL CHECK (psych_sheet_rank > 0),

  CONSTRAINT unique_prediction_form_event_rank
    UNIQUE (prediction_form_id, event, psych_sheet_rank),
  CONSTRAINT unique_prediction_form_competitor
    UNIQUE (prediction_form_id, event_competitor_id) -- CODEX'S FIX: supports composite foreign keys that enforce same-form references
);

-- PREDICTION ANSWER TABLE
CREATE TABLE prediction_answers (
  answer_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  prediction_form_id UUID NOT NULL, -- CODEX'S FIX: stores the form so the foreign key can enforce that the answer's competitor belongs to it
  event_competitor_id UUID NOT NULL,
  placement placement NOT NULL,

  CONSTRAINT prediction_answer_form_competitor_fk
    FOREIGN KEY (prediction_form_id, event_competitor_id)
    REFERENCES prediction_event_competitors (prediction_form_id, event_competitor_id)
    ON DELETE CASCADE -- CODEX'S FIX: enforces that the answer and competitor belong to the same form
);

-- PREDICTION SUBMISSION TABLE
CREATE TABLE prediction_submissions (
  prediction_submission_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  prediction_form_id UUID NOT NULL REFERENCES prediction_forms(prediction_form_id) ON DELETE CASCADE,
  user_id INT NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
  score INT NOT NULL DEFAULT 0,
  wants_prize BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT unique_prediction_submission_form_user
    UNIQUE (prediction_form_id, user_id), -- CODEX'S FIX: enforces one submission per user per form
  CONSTRAINT unique_prediction_submission_id_form
    UNIQUE (prediction_submission_id, prediction_form_id) -- CODEX'S FIX: supports the composite selection foreign key
);

-- NATIONAL RECORD TABLE
CREATE TABLE national_records (
  record_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  holder_name TEXT NOT NULL,
  wca_id VARCHAR(10),
  competition_name TEXT NOT NULL,
  record_date DATE,
  record_caption TEXT,
  type record_type NOT NULL,
  event event_type NOT NULL,
  result TEXT,
  is_current BOOLEAN NOT NULL DEFAULT TRUE,
  image_key TEXT,
  image_mime_type TEXT,
  image_width INT,
  image_height INT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- NATIONAL CHAMPION TABLE
CREATE TABLE national_champions (
  champion_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  year INT NOT NULL CHECK (year >= 1982),
  event event_type NOT NULL,

  CONSTRAINT unique_year_event_name UNIQUE (year, event, name)
);

-- JOIN TABLES

-- USER COMPETITION TABLE (M:N STAFFS)
CREATE TABLE users_competitions (
  user_id INT NOT NULL REFERENCES users(user_id),
  competition_id VARCHAR(32) NOT NULL REFERENCES competitions(competition_id),
  role competition_role NOT NULL DEFAULT 'scoretaker',

  PRIMARY KEY (user_id, competition_id)
);

-- COMPETITION VENUE TABLE (M:N HELD_AT)
CREATE TABLE competitions_venues (
  competition_id VARCHAR(32) NOT NULL REFERENCES competitions(competition_id) ON DELETE CASCADE,
  venue_id UUID NOT NULL REFERENCES competition_venues(venue_id) ON DELETE RESTRICT,

  PRIMARY KEY (competition_id, venue_id)
);

-- COMPETITION PROPOSAL VENUE TABLE (M:N TAKES_PLACE_AT)
CREATE TABLE competition_proposals_venues (
  proposal_id UUID NOT NULL REFERENCES competition_proposals(proposal_id) ON DELETE CASCADE,
  venue_id UUID NOT NULL REFERENCES competition_venues(venue_id) ON DELETE RESTRICT,

  PRIMARY KEY (proposal_id, venue_id)
);

-- USER COMPETITION PROPOSAL TABLE (M:N PROPOSED_TO_ORGANIZE)
CREATE TABLE users_competition_proposals (
  user_id INT NOT NULL REFERENCES users(user_id),
  proposal_id UUID NOT NULL REFERENCES competition_proposals(proposal_id),

  PRIMARY KEY (user_id, proposal_id)
);

-- PREDICTION SUBMISSION EVENT COMPETITOR TABLE (M:N SELECTS)
CREATE TABLE prediction_submissions_event_competitors (
  prediction_submission_id UUID NOT NULL,
  prediction_form_id UUID NOT NULL, -- CODEX'S FIX: stores the form ID for same-form consistency checks
  event_competitor_id UUID NOT NULL,
  placement placement NOT NULL,
  score INT NOT NULL DEFAULT 0,
  status prediction_status NOT NULL DEFAULT 'pending',

  PRIMARY KEY (prediction_submission_id, event_competitor_id),

  CONSTRAINT prediction_selection_submission_form_fk
    FOREIGN KEY (prediction_submission_id, prediction_form_id)
    REFERENCES prediction_submissions (prediction_submission_id, prediction_form_id)
    ON DELETE CASCADE, -- CODEX'S FIX: requires the selection's form to match its submission's form

  CONSTRAINT prediction_selection_competitor_form_fk
    FOREIGN KEY (prediction_form_id, event_competitor_id)
    REFERENCES prediction_event_competitors (prediction_form_id, event_competitor_id)
    ON DELETE CASCADE -- CODEX'S FIX: requires the selected competitor to belong to that form
);
