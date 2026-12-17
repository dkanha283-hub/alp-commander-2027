-- ============================================================================
-- ALP COMMANDER 2027 — Supabase PostgreSQL Schema with Row Level Security (RLS)
-- Project: PROJ-002 (NEXORA AI)
-- Covers all 15 required tables from Section 16 of the Master Prompt.
-- Run inside Supabase SQL Editor when enabling optional cloud sync/auth.
-- ============================================================================

create extension if not exists "pgcrypto";

-- 1. User Profiles
create table if not exists public.user_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  target_exam text not null default 'RRB ALP 2027',
  exam_date date, -- nullable until official 2027 notification is released
  qualification text not null default 'ITI Electrician',
  category text not null default 'OBC-NCL',
  cbat_language text not null default 'English',
  daily_available_minutes integer not null default 180 check (daily_available_minutes between 30 and 720),
  study_start_time time not null default '06:30',
  study_end_time time not null default '21:00',
  theme text not null default 'dark' check (theme in ('dark', 'light', 'system')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 2. Subjects
create table if not exists public.subjects (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  stage text not null check (stage in ('CBT-1', 'CBT-2 Part A', 'CBT-2 Part B', 'CBAT', 'Revision')),
  name text not null,
  daily_default_minutes integer not null default 30,
  is_weak boolean not null default false,
  priority integer not null default 2 check (priority between 1 and 5),
  created_at timestamptz not null default now()
);

-- 3. Syllabus Chapters
create table if not exists public.syllabus_chapters (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  subject_id uuid not null references public.subjects(id) on delete cascade,
  title text not null,
  reference_source text not null default 'Official RRB / DGT CTS',
  difficulty text not null default 'Medium' check (difficulty in ('Easy', 'Medium', 'Hard')),
  completion_pct numeric(5,2) not null default 0,
  is_custom boolean not null default false,
  created_at timestamptz not null default now()
);

-- 4. Topics
create table if not exists public.topics (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  chapter_id uuid not null references public.syllabus_chapters(id) on delete cascade,
  title text not null,
  status text not null default 'Not started' check (status in ('Not started', 'In progress', 'Completed', 'Partially completed', 'Missed', 'Rescheduled')),
  confidence integer not null default 1 check (confidence between 1 and 5),
  next_revision_date date,
  created_at timestamptz not null default now()
);

-- 5. Daily Schedules
create table if not exists public.daily_schedules (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  schedule_date date not null,
  planned_minutes integer not null default 180,
  actual_minutes integer not null default 0,
  is_holiday boolean not null default false,
  notes text,
  unique (user_id, schedule_date)
);

-- 6. Study Tasks
create table if not exists public.study_tasks (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  schedule_date date not null,
  subject text not null,
  stage text not null,
  chapter text,
  topic text not null,
  planned_minutes integer not null default 30,
  actual_minutes integer not null default 0,
  priority text not null default 'High' check (priority in ('Low', 'Medium', 'High', 'Critical')),
  difficulty text not null default 'Medium' check (difficulty in ('Easy', 'Medium', 'Hard')),
  status text not null default 'Not started' check (status in ('Not started', 'In progress', 'Completed', 'Partially completed', 'Missed', 'Rescheduled')),
  attempted integer not null default 0,
  correct integer not null default 0,
  incorrect integer not null default 0,
  accuracy_pct numeric(5,2) generated always as (
    case when attempted > 0 then round((correct::numeric / attempted::numeric) * 100, 2) else 0 end
  ) stored,
  mistakes_note text,
  revision_date date,
  created_at timestamptz not null default now()
);

-- 7. Study Sessions (Timer logs)
create table if not exists public.study_sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  task_id uuid references public.study_tasks(id) on delete set null,
  started_at timestamptz not null default now(),
  ended_at timestamptz,
  duration_minutes numeric(8,2) not null default 0,
  notes text
);

-- 8. Missed Tasks
create table if not exists public.missed_tasks (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  task_id uuid references public.study_tasks(id) on delete cascade,
  missed_date date not null,
  reason_category text not null check (reason_category in (
    'External work', 'B.Tech examination', 'Other competitive examination',
    'Personal emergency', 'Health or fatigue', 'Insufficient time',
    'Difficult topic', 'Lack of motivation', 'Other reason'
  )),
  custom_explanation text,
  resolved boolean not null default false,
  created_at timestamptz not null default now()
);

-- 9. Rescheduling History
create table if not exists public.rescheduling_history (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  strategy text not null check (strategy in ('Balanced', 'Priority-based', 'Intensive')),
  explanation text not null,
  changes_json jsonb not null default '[]'::jsonb,
  approved_by_user boolean not null default false,
  created_at timestamptz not null default now()
);

-- 10. External Commitments
create table if not exists public.external_commitments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null,
  commitment_type text not null check (commitment_type in ('B.Tech Exam', 'GATE Prep', 'Other Exam', 'Lab/Work', 'Personal', 'Holiday')),
  event_date date not null,
  start_time time,
  end_time time,
  importance text not null default 'High' check (importance in ('Low', 'Medium', 'High', 'Critical')),
  prep_requirements text,
  created_at timestamptz not null default now()
);

-- 11. Mock Examinations
create table if not exists public.mock_examinations (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  exam_type text not null check (exam_type in ('CBT-1', 'CBT-2 Part A', 'CBT-2 Part B', 'CBAT')),
  title text not null,
  exam_date date not null,
  total_questions integer not null,
  correct integer not null default 0,
  incorrect integer not null default 0,
  unattempted integer not null default 0,
  time_taken_minutes integer not null default 0,
  net_score numeric(7,2) generated always as (correct::numeric - (incorrect::numeric / 3.0)) stored,
  accuracy_pct numeric(5,2) generated always as (
    case when (correct + incorrect) > 0 then round((correct::numeric / (correct + incorrect)::numeric) * 100, 2) else 0 end
  ) stored,
  weak_chapters text,
  ai_analysis text,
  created_at timestamptz not null default now()
);

-- 12. Question Performance
create table if not exists public.question_performance (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  mock_id uuid references public.mock_examinations(id) on delete cascade,
  subject text not null,
  chapter text,
  attempted integer not null default 0,
  correct integer not null default 0,
  incorrect integer not null default 0,
  avg_seconds numeric(6,2) not null default 0
);

-- 13. Error Notebook
create table if not exists public.error_notebook (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  question_text text not null,
  correct_answer text not null,
  my_wrong_answer text not null,
  subject text not null,
  topic text not null,
  mistake_category text not null check (mistake_category in (
    'Conceptual error', 'Calculation error', 'Misreading',
    'Guessing', 'Time pressure', 'Memory failure', 'Lack of practice'
  )),
  explanation text,
  correct_method text,
  revision_date date not null,
  revision_interval_days integer not null default 1,
  mastered boolean not null default false,
  created_at timestamptz not null default now()
);

-- 14. Revision Schedules
create table if not exists public.revision_schedules (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  source_type text not null check (source_type in ('Task', 'Error', 'Topic')),
  source_id uuid,
  title text not null,
  due_date date not null,
  interval_days integer not null default 3,
  completed boolean not null default false
);

-- 15. Notifications
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  category text not null,
  message text not null,
  severity text not null default 'info' check (severity in ('info', 'warning', 'success', 'critical')),
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);

-- ============================================================================
-- Enable Row Level Security (RLS) on every table — strict user isolation
-- ============================================================================
do $$
declare
  t text;
begin
  foreach t in array array[
    'user_profiles', 'subjects', 'syllabus_chapters', 'topics',
    'daily_schedules', 'study_tasks', 'study_sessions', 'missed_tasks',
    'rescheduling_history', 'external_commitments', 'mock_examinations',
    'question_performance', 'error_notebook', 'revision_schedules', 'notifications'
  ]
  loop
    execute format('alter table public.%I enable row level security;', t);
    if t = 'user_profiles' then
      execute format('create policy "%s_own" on public.%I for all using (auth.uid() = id) with check (auth.uid() = id);', t, t);
    else
      execute format('create policy "%s_own" on public.%I for all using (auth.uid() = user_id) with check (auth.uid() = user_id);', t, t);
    end if;
  end loop;
end $$;
