-- Create enum type "user_role"
CREATE TYPE "user_role" AS ENUM ('user', 'admin', 'delegate', 'superuser');
-- Create enum type "competition_status"
CREATE TYPE "competition_status" AS ENUM ('proposed', 'rejected', 'published');
-- Create enum type "event_type"
CREATE TYPE "event_type" AS ENUM ('333', '222', '444', '555', '666', '777', '333bf', '333fm', '333oh', 'clock', 'minx', 'pyram', 'skewb', 'sq1', '444bf', '555bf', '333mbf', 'fto', '333ft', 'magic', 'mmagic', '333mbo');
-- Create enum type "registration_status"
CREATE TYPE "registration_status" AS ENUM ('pending', 'accepted', 'waiting', 'cancelled', 'rejected');
-- Create enum type "round_format"
CREATE TYPE "round_format" AS ENUM ('bo1', 'bo2', 'bo3', 'mo3', 'ao5', 'bo5', 'h2h');
-- Create enum type "placement"
CREATE TYPE "placement" AS ENUM ('champion', 'first_runner_up', 'second_runner_up');
-- Create enum type "record_type"
CREATE TYPE "record_type" AS ENUM ('single', 'average');
-- Create enum type "competition_role"
CREATE TYPE "competition_role" AS ENUM ('delegate', 'main_organizer', 'co_organizer', 'scoretaker');
-- Create enum type "prediction_status"
CREATE TYPE "prediction_status" AS ENUM ('pending', 'correct', 'podium', 'incorrect');
-- Create "national_champions" table
CREATE TABLE "national_champions" (
  "champion_id" uuid NOT NULL DEFAULT gen_random_uuid(),
  "name" text NOT NULL,
  "year" integer NOT NULL,
  "event" "event_type" NOT NULL,
  PRIMARY KEY ("champion_id"),
  CONSTRAINT "unique_year_event_name" UNIQUE ("year", "event", "name"),
  CONSTRAINT "national_champions_year_check" CHECK (year >= 1982)
);
-- Create "national_records" table
CREATE TABLE "national_records" (
  "record_id" integer NOT NULL GENERATED ALWAYS AS IDENTITY,
  "holder_name" text NOT NULL,
  "wca_id" character varying(10) NULL,
  "competition_name" text NOT NULL,
  "record_date" date NULL,
  "record_caption" text NULL,
  "type" "record_type" NOT NULL,
  "event" "event_type" NOT NULL,
  "result" text NULL,
  "is_current" boolean NOT NULL DEFAULT true,
  "image_key" text NULL,
  "image_mime_type" text NULL,
  "image_width" integer NULL,
  "image_height" integer NULL,
  "created_at" timestamptz NOT NULL DEFAULT now(),
  "updated_at" timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY ("record_id")
);
-- Create "users" table
CREATE TABLE "users" (
  "user_id" integer NOT NULL,
  "role" "user_role" NOT NULL DEFAULT 'user',
  PRIMARY KEY ("user_id")
);
-- Create "competition_proposals" table
CREATE TABLE "competition_proposals" (
  "proposal_id" uuid NOT NULL DEFAULT gen_random_uuid(),
  "proposed_by_user_id" integer NOT NULL,
  "planned_station_number" integer NOT NULL,
  "reason_of_main_event" text NULL,
  PRIMARY KEY ("proposal_id"),
  CONSTRAINT "competition_proposals_proposed_by_user_id_fkey" FOREIGN KEY ("proposed_by_user_id") REFERENCES "users" ("user_id") ON UPDATE NO ACTION ON DELETE CASCADE,
  CONSTRAINT "competition_proposals_planned_station_number_check" CHECK (planned_station_number > 0)
);
-- Create "competitions" table
CREATE TABLE "competitions" (
  "competition_id" character varying(32) NOT NULL,
  "proposal_id" uuid NULL,
  "name" character varying(50) NOT NULL,
  "short_name" character varying(45) NULL,
  "name_reason" text NULL,
  "description" text NULL,
  "country" character varying(2) NOT NULL DEFAULT 'TH',
  "province" character varying(2) NULL,
  "start_date" date NULL,
  "end_date" date NULL,
  "competitor_limit" integer NULL,
  "status" "competition_status" NOT NULL DEFAULT 'proposed',
  "accepts_onsite" boolean NOT NULL DEFAULT false,
  "currency" character varying(3) NOT NULL DEFAULT 'THB',
  "registration_open_datetime" timestamptz NOT NULL,
  "registration_close_datetime" timestamptz NOT NULL,
  "registration_is_open" boolean NULL,
  "registration_base_fee" integer NOT NULL DEFAULT 0,
  "registration_per_event_fee" integer NOT NULL DEFAULT 0,
  "refund_deadline" timestamptz NOT NULL,
  "refund_percentage" integer NULL DEFAULT 0,
  "guest_entry_fee" integer NULL DEFAULT 0,
  "is_wca_official" boolean NULL DEFAULT false,
  PRIMARY KEY ("competition_id"),
  CONSTRAINT "competitions_name_key" UNIQUE ("name"),
  CONSTRAINT "competitions_proposal_id_key" UNIQUE ("proposal_id"),
  CONSTRAINT "competitions_short_name_key" UNIQUE ("short_name"),
  CONSTRAINT "competitions_proposal_id_fkey" FOREIGN KEY ("proposal_id") REFERENCES "competition_proposals" ("proposal_id") ON UPDATE NO ACTION ON DELETE SET NULL,
  CONSTRAINT "competitions_guest_entry_fee_check" CHECK (guest_entry_fee >= 0),
  CONSTRAINT "competitions_refund_percentage_check" CHECK (refund_percentage >= 0),
  CONSTRAINT "competitions_registration_base_fee_check" CHECK (registration_base_fee >= 0),
  CONSTRAINT "competitions_registration_per_event_fee_check" CHECK (registration_per_event_fee >= 0)
);
-- Create "competition_events" table
CREATE TABLE "competition_events" (
  "competition_id" character varying(32) NOT NULL,
  "event" "event_type" NOT NULL,
  "max_age" integer NOT NULL DEFAULT 0,
  PRIMARY KEY ("competition_id", "event"),
  CONSTRAINT "competition_events_competition_id_fkey" FOREIGN KEY ("competition_id") REFERENCES "competitions" ("competition_id") ON UPDATE NO ACTION ON DELETE CASCADE,
  CONSTRAINT "competition_events_max_age_check" CHECK (max_age >= 0)
);
-- Create "competition_rounds" table
CREATE TABLE "competition_rounds" (
  "competition_id" character varying(32) NOT NULL,
  "event" "event_type" NOT NULL,
  "round_number" integer NOT NULL,
  "time_limit" integer NOT NULL,
  "cutoff" integer NULL,
  "proceed" numeric NULL,
  "format" "round_format" NOT NULL,
  "is_open" boolean NOT NULL DEFAULT false,
  "is_dual_round" boolean NOT NULL DEFAULT false,
  PRIMARY KEY ("competition_id", "event", "round_number"),
  CONSTRAINT "competition_rounds_competition_id_event_fkey" FOREIGN KEY ("competition_id", "event") REFERENCES "competition_events" ("competition_id", "event") ON UPDATE NO ACTION ON DELETE CASCADE,
  CONSTRAINT "competition_rounds_round_number_check" CHECK (round_number > 0)
);
-- Create "competitors" table
CREATE TABLE "competitors" (
  "competitor_id" uuid NOT NULL DEFAULT gen_random_uuid(),
  "user_id" integer NOT NULL,
  "wca_id" character varying(10) NULL,
  "name" text NOT NULL,
  "region" character varying(2) NOT NULL,
  PRIMARY KEY ("competitor_id"),
  CONSTRAINT "competitors_user_id_key" UNIQUE ("user_id"),
  CONSTRAINT "competitors_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users" ("user_id") ON UPDATE NO ACTION ON DELETE NO ACTION
);
-- Create "competition_registrations" table
CREATE TABLE "competition_registrations" (
  "competition_id" character varying(32) NOT NULL,
  "registration_number" integer NOT NULL,
  "competitor_id" uuid NOT NULL,
  "status" "registration_status" NOT NULL DEFAULT 'pending',
  "paid_amount" integer NOT NULL DEFAULT 0,
  "guest_count" integer NOT NULL DEFAULT 0,
  "registered_at" timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY ("competition_id", "registration_number"),
  CONSTRAINT "unique_competition_competitor" UNIQUE ("competition_id", "competitor_id"),
  CONSTRAINT "competition_registrations_competition_id_fkey" FOREIGN KEY ("competition_id") REFERENCES "competitions" ("competition_id") ON UPDATE NO ACTION ON DELETE CASCADE,
  CONSTRAINT "competition_registrations_competitor_id_fkey" FOREIGN KEY ("competitor_id") REFERENCES "competitors" ("competitor_id") ON UPDATE NO ACTION ON DELETE RESTRICT,
  CONSTRAINT "competition_registrations_guest_count_check" CHECK (guest_count >= 0),
  CONSTRAINT "competition_registrations_paid_amount_check" CHECK (paid_amount >= 0),
  CONSTRAINT "competition_registrations_registration_number_check" CHECK (registration_number > 0)
);
-- Create "competition_registrations_events" table
CREATE TABLE "competition_registrations_events" (
  "competition_id" character varying(32) NOT NULL,
  "registration_number" integer NOT NULL,
  "event" "event_type" NOT NULL,
  PRIMARY KEY ("competition_id", "registration_number", "event"),
  CONSTRAINT "competition_registrations_eve_competition_id_registration__fkey" FOREIGN KEY ("competition_id", "registration_number") REFERENCES "competition_registrations" ("competition_id", "registration_number") ON UPDATE NO ACTION ON DELETE CASCADE,
  CONSTRAINT "competition_registrations_events_competition_id_event_fkey" FOREIGN KEY ("competition_id", "event") REFERENCES "competition_events" ("competition_id", "event") ON UPDATE NO ACTION ON DELETE CASCADE
);
-- Create "competition_results" table
CREATE TABLE "competition_results" (
  "result_id" uuid NOT NULL DEFAULT gen_random_uuid(),
  "competition_id" character varying(32) NOT NULL,
  "event" "event_type" NOT NULL,
  "round_number" integer NOT NULL,
  "registration_number" integer NOT NULL,
  "is_counted" boolean NOT NULL DEFAULT true,
  "best" integer NULL,
  "average" integer NULL,
  "ranking" integer NULL,
  PRIMARY KEY ("result_id"),
  CONSTRAINT "unique_registration_round_result" UNIQUE ("competition_id", "event", "round_number", "registration_number"),
  CONSTRAINT "competition_results_competition_id_event_round_number_fkey" FOREIGN KEY ("competition_id", "event", "round_number") REFERENCES "competition_rounds" ("competition_id", "event", "round_number") ON UPDATE NO ACTION ON DELETE CASCADE,
  CONSTRAINT "competition_results_competition_id_registration_number_eve_fkey" FOREIGN KEY ("competition_id", "registration_number", "event") REFERENCES "competition_registrations_events" ("competition_id", "registration_number", "event") ON UPDATE NO ACTION ON DELETE CASCADE,
  CONSTRAINT "competition_results_ranking_check" CHECK (ranking > 0)
);
-- Create "competition_attempts" table
CREATE TABLE "competition_attempts" (
  "result_id" uuid NOT NULL,
  "attempt_number" integer NOT NULL,
  "value" integer NOT NULL,
  PRIMARY KEY ("result_id", "attempt_number"),
  CONSTRAINT "competition_attempts_result_id_fkey" FOREIGN KEY ("result_id") REFERENCES "competition_results" ("result_id") ON UPDATE NO ACTION ON DELETE CASCADE,
  CONSTRAINT "competition_attempts_attempt_number_check" CHECK ((attempt_number >= 1) AND (attempt_number <= 5)),
  CONSTRAINT "competition_attempts_value_check" CHECK ((value > 0) OR (value = ANY (ARRAY['-1'::integer, '-2'::integer])))
);
-- Create "competition_venues" table
CREATE TABLE "competition_venues" (
  "venue_id" uuid NOT NULL DEFAULT gen_random_uuid(),
  "name" text NOT NULL,
  "address" text NOT NULL,
  "details" text NOT NULL,
  "website" text NULL,
  "type" text NULL,
  "open_time" time NULL,
  "close_time" time NULL,
  "google_maps_url" text NOT NULL,
  "estimated_space" numeric(10,2) NULL,
  "accessibility" text NULL,
  "photo_url" text NULL,
  PRIMARY KEY ("venue_id"),
  CONSTRAINT "competition_venues_estimated_space_check" CHECK (estimated_space > (0)::numeric)
);
-- Create "competition_proposals_venues" table
CREATE TABLE "competition_proposals_venues" (
  "proposal_id" uuid NOT NULL,
  "venue_id" uuid NOT NULL,
  PRIMARY KEY ("proposal_id", "venue_id"),
  CONSTRAINT "competition_proposals_venues_proposal_id_fkey" FOREIGN KEY ("proposal_id") REFERENCES "competition_proposals" ("proposal_id") ON UPDATE NO ACTION ON DELETE CASCADE,
  CONSTRAINT "competition_proposals_venues_venue_id_fkey" FOREIGN KEY ("venue_id") REFERENCES "competition_venues" ("venue_id") ON UPDATE NO ACTION ON DELETE RESTRICT
);
-- Create "competition_rooms" table
CREATE TABLE "competition_rooms" (
  "room_id" uuid NOT NULL DEFAULT gen_random_uuid(),
  "venue_id" uuid NOT NULL,
  "name" text NOT NULL,
  PRIMARY KEY ("room_id"),
  CONSTRAINT "unique_venue_room_name" UNIQUE ("venue_id", "name"),
  CONSTRAINT "competition_rooms_venue_id_fkey" FOREIGN KEY ("venue_id") REFERENCES "competition_venues" ("venue_id") ON UPDATE NO ACTION ON DELETE CASCADE
);
-- Create "competition_schedule_activities" table
CREATE TABLE "competition_schedule_activities" (
  "activity_id" uuid NOT NULL DEFAULT gen_random_uuid(),
  "competition_id" character varying(32) NOT NULL,
  "parent_activity_id" uuid NULL,
  "room_id" uuid NOT NULL,
  "event" "event_type" NULL,
  "round_number" integer NULL,
  "name" text NOT NULL,
  "start_datetime" timestamptz NOT NULL,
  "end_datetime" timestamptz NOT NULL,
  PRIMARY KEY ("activity_id"),
  CONSTRAINT "competition_schedule_activiti_competition_id_event_round_n_fkey" FOREIGN KEY ("competition_id", "event", "round_number") REFERENCES "competition_rounds" ("competition_id", "event", "round_number") ON UPDATE NO ACTION ON DELETE SET NULL,
  CONSTRAINT "competition_schedule_activities_competition_id_fkey" FOREIGN KEY ("competition_id") REFERENCES "competitions" ("competition_id") ON UPDATE NO ACTION ON DELETE CASCADE,
  CONSTRAINT "competition_schedule_activities_parent_activity_id_fkey" FOREIGN KEY ("parent_activity_id") REFERENCES "competition_schedule_activities" ("activity_id") ON UPDATE NO ACTION ON DELETE CASCADE,
  CONSTRAINT "competition_schedule_activities_room_id_fkey" FOREIGN KEY ("room_id") REFERENCES "competition_rooms" ("room_id") ON UPDATE NO ACTION ON DELETE RESTRICT,
  CONSTRAINT "check_activity_not_self_parent" CHECK (parent_activity_id IS DISTINCT FROM activity_id),
  CONSTRAINT "check_activity_round_pair" CHECK ((event IS NULL) = (round_number IS NULL)),
  CONSTRAINT "check_activity_time_range" CHECK (end_datetime > start_datetime)
);
-- Create "competitions_venues" table
CREATE TABLE "competitions_venues" (
  "competition_id" character varying(32) NOT NULL,
  "venue_id" uuid NOT NULL,
  PRIMARY KEY ("competition_id", "venue_id"),
  CONSTRAINT "competitions_venues_competition_id_fkey" FOREIGN KEY ("competition_id") REFERENCES "competitions" ("competition_id") ON UPDATE NO ACTION ON DELETE CASCADE,
  CONSTRAINT "competitions_venues_venue_id_fkey" FOREIGN KEY ("venue_id") REFERENCES "competition_venues" ("venue_id") ON UPDATE NO ACTION ON DELETE RESTRICT
);
-- Create "prediction_forms" table
CREATE TABLE "prediction_forms" (
  "prediction_form_id" uuid NOT NULL DEFAULT gen_random_uuid(),
  "competition_id" character varying(32) NULL,
  "name" text NOT NULL,
  "open_time" timestamptz NOT NULL DEFAULT now(),
  "close_time" timestamptz NOT NULL,
  "is_open" boolean NULL,
  "is_thai_only" boolean NOT NULL DEFAULT false,
  "created_at" timestamptz NOT NULL DEFAULT now(),
  "updated_at" timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY ("prediction_form_id"),
  CONSTRAINT "prediction_forms_competition_id_fkey" FOREIGN KEY ("competition_id") REFERENCES "competitions" ("competition_id") ON UPDATE NO ACTION ON DELETE SET NULL
);
-- Create "prediction_event_competitors" table
CREATE TABLE "prediction_event_competitors" (
  "event_competitor_id" uuid NOT NULL DEFAULT gen_random_uuid(),
  "prediction_form_id" uuid NOT NULL,
  "name" text NOT NULL,
  "wca_id" character varying(10) NULL,
  "country_iso2" character varying(2) NOT NULL,
  "event" "event_type" NOT NULL,
  "psych_sheet_rank" integer NOT NULL,
  PRIMARY KEY ("event_competitor_id"),
  CONSTRAINT "unique_prediction_form_competitor" UNIQUE ("prediction_form_id", "event_competitor_id"),
  CONSTRAINT "unique_prediction_form_event_rank" UNIQUE ("prediction_form_id", "event", "psych_sheet_rank"),
  CONSTRAINT "prediction_event_competitors_prediction_form_id_fkey" FOREIGN KEY ("prediction_form_id") REFERENCES "prediction_forms" ("prediction_form_id") ON UPDATE NO ACTION ON DELETE CASCADE,
  CONSTRAINT "prediction_event_competitors_psych_sheet_rank_check" CHECK (psych_sheet_rank > 0)
);
-- Create "prediction_answers" table
CREATE TABLE "prediction_answers" (
  "answer_id" uuid NOT NULL DEFAULT gen_random_uuid(),
  "prediction_form_id" uuid NOT NULL,
  "event_competitor_id" uuid NOT NULL,
  "placement" "placement" NOT NULL,
  PRIMARY KEY ("answer_id"),
  CONSTRAINT "prediction_answer_form_competitor_fk" FOREIGN KEY ("prediction_form_id", "event_competitor_id") REFERENCES "prediction_event_competitors" ("prediction_form_id", "event_competitor_id") ON UPDATE NO ACTION ON DELETE CASCADE
);
-- Create "prediction_submissions" table
CREATE TABLE "prediction_submissions" (
  "prediction_submission_id" uuid NOT NULL DEFAULT gen_random_uuid(),
  "prediction_form_id" uuid NOT NULL,
  "user_id" integer NOT NULL,
  "score" integer NOT NULL DEFAULT 0,
  "wants_prize" boolean NOT NULL DEFAULT false,
  "created_at" timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY ("prediction_submission_id"),
  CONSTRAINT "unique_prediction_submission_form_user" UNIQUE ("prediction_form_id", "user_id"),
  CONSTRAINT "unique_prediction_submission_id_form" UNIQUE ("prediction_submission_id", "prediction_form_id"),
  CONSTRAINT "prediction_submissions_prediction_form_id_fkey" FOREIGN KEY ("prediction_form_id") REFERENCES "prediction_forms" ("prediction_form_id") ON UPDATE NO ACTION ON DELETE CASCADE,
  CONSTRAINT "prediction_submissions_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users" ("user_id") ON UPDATE NO ACTION ON DELETE CASCADE
);
-- Create "prediction_submissions_event_competitors" table
CREATE TABLE "prediction_submissions_event_competitors" (
  "prediction_submission_id" uuid NOT NULL,
  "prediction_form_id" uuid NOT NULL,
  "event_competitor_id" uuid NOT NULL,
  "placement" "placement" NOT NULL,
  "score" integer NOT NULL DEFAULT 0,
  "status" "prediction_status" NOT NULL DEFAULT 'pending',
  PRIMARY KEY ("prediction_submission_id", "event_competitor_id"),
  CONSTRAINT "prediction_selection_competitor_form_fk" FOREIGN KEY ("prediction_form_id", "event_competitor_id") REFERENCES "prediction_event_competitors" ("prediction_form_id", "event_competitor_id") ON UPDATE NO ACTION ON DELETE CASCADE,
  CONSTRAINT "prediction_selection_submission_form_fk" FOREIGN KEY ("prediction_submission_id", "prediction_form_id") REFERENCES "prediction_submissions" ("prediction_submission_id", "prediction_form_id") ON UPDATE NO ACTION ON DELETE CASCADE
);
-- Create "proposed_budgets" table
CREATE TABLE "proposed_budgets" (
  "proposal_id" uuid NOT NULL,
  "registration_fee" integer NOT NULL DEFAULT 0,
  "sponsor" integer NOT NULL DEFAULT 0,
  "donation" integer NOT NULL DEFAULT 0,
  "venue_fee" integer NOT NULL DEFAULT 0,
  "meal_fee" integer NOT NULL DEFAULT 0,
  "printing_fee" integer NOT NULL DEFAULT 0,
  "certificate_fee" integer NOT NULL DEFAULT 0,
  "name_tag_fee" integer NOT NULL DEFAULT 0,
  "award_fee" integer NOT NULL DEFAULT 0,
  "delegate_expense" integer NOT NULL DEFAULT 0,
  "gift_fee" integer NOT NULL DEFAULT 0,
  "wca_due_fee" integer NOT NULL DEFAULT 0,
  "stripe_fee" integer NOT NULL DEFAULT 0,
  "equipment_charging_fee" integer NOT NULL DEFAULT 0,
  PRIMARY KEY ("proposal_id"),
  CONSTRAINT "proposed_budgets_proposal_id_fkey" FOREIGN KEY ("proposal_id") REFERENCES "competition_proposals" ("proposal_id") ON UPDATE NO ACTION ON DELETE CASCADE,
  CONSTRAINT "proposed_budgets_award_fee_check" CHECK (award_fee >= 0),
  CONSTRAINT "proposed_budgets_certificate_fee_check" CHECK (certificate_fee >= 0),
  CONSTRAINT "proposed_budgets_delegate_expense_check" CHECK (delegate_expense >= 0),
  CONSTRAINT "proposed_budgets_donation_check" CHECK (donation >= 0),
  CONSTRAINT "proposed_budgets_equipment_charging_fee_check" CHECK (equipment_charging_fee >= 0),
  CONSTRAINT "proposed_budgets_gift_fee_check" CHECK (gift_fee >= 0),
  CONSTRAINT "proposed_budgets_meal_fee_check" CHECK (meal_fee >= 0),
  CONSTRAINT "proposed_budgets_name_tag_fee_check" CHECK (name_tag_fee >= 0),
  CONSTRAINT "proposed_budgets_printing_fee_check" CHECK (printing_fee >= 0),
  CONSTRAINT "proposed_budgets_registration_fee_check" CHECK (registration_fee >= 0),
  CONSTRAINT "proposed_budgets_sponsor_check" CHECK (sponsor >= 0),
  CONSTRAINT "proposed_budgets_stripe_fee_check" CHECK (stripe_fee >= 0),
  CONSTRAINT "proposed_budgets_venue_fee_check" CHECK (venue_fee >= 0),
  CONSTRAINT "proposed_budgets_wca_due_fee_check" CHECK (wca_due_fee >= 0)
);
-- Create "users_competition_proposals" table
CREATE TABLE "users_competition_proposals" (
  "user_id" integer NOT NULL,
  "proposal_id" uuid NOT NULL,
  PRIMARY KEY ("user_id", "proposal_id"),
  CONSTRAINT "users_competition_proposals_proposal_id_fkey" FOREIGN KEY ("proposal_id") REFERENCES "competition_proposals" ("proposal_id") ON UPDATE NO ACTION ON DELETE NO ACTION,
  CONSTRAINT "users_competition_proposals_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users" ("user_id") ON UPDATE NO ACTION ON DELETE NO ACTION
);
-- Create "users_competitions" table
CREATE TABLE "users_competitions" (
  "user_id" integer NOT NULL,
  "competition_id" character varying(32) NOT NULL,
  "role" "competition_role" NOT NULL DEFAULT 'scoretaker',
  PRIMARY KEY ("user_id", "competition_id"),
  CONSTRAINT "users_competitions_competition_id_fkey" FOREIGN KEY ("competition_id") REFERENCES "competitions" ("competition_id") ON UPDATE NO ACTION ON DELETE NO ACTION,
  CONSTRAINT "users_competitions_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users" ("user_id") ON UPDATE NO ACTION ON DELETE NO ACTION
);
