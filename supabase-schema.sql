-- The Marshall Exam Platform — multi-exam schema
-- Run the complete script in Supabase SQL Editor.
-- Public students can read published exam content and INSERT answers only.
-- Registered teachers can create/edit exams and read/update submissions.
-- Answer keys are stored in exams.answer_key, which is never selectable by anon.

create extension if not exists pgcrypto;

create table if not exists public.exam_teachers (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.exams (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique check (char_length(slug) between 2 and 100),
  title text not null check (char_length(title) between 2 and 240),
  subtitle text not null default '',
  course text not null default '',
  teacher_label text not null default '',
  status text not null default 'draft' check (status in ('draft','published','closed')),
  open_at timestamptz,
  close_at timestamptz,
  duration_minutes integer not null default 60 check (duration_minutes between 0 and 600),
  max_warnings smallint not null default 3 check (max_warnings between 1 and 10),
  sections jsonb not null default '[]'::jsonb check (jsonb_typeof(sections) = 'array'),
  answer_key jsonb not null default '{}'::jsonb check (jsonb_typeof(answer_key) = 'object'),
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.exam_submissions (
  id uuid primary key default gen_random_uuid(),
  exam_id uuid references public.exams(id) on delete cascade,
  created_at timestamptz not null default now(),
  student_name text not null check (char_length(student_name) between 3 and 180),
  student_phone text not null check (char_length(student_phone) between 7 and 40),
  security_warnings smallint not null default 0 check (security_warnings between 0 and 10),
  auto_submitted boolean not null default false,
  answers jsonb not null default '{}'::jsonb check (jsonb_typeof(answers) = 'object'),
  answers_summary text not null default '',
  grade numeric(8,2),
  teacher_feedback text not null default '',
  reviewed_at timestamptz,
  constraint exam_submissions_grade_nonnegative check (grade is null or grade >= 0)
);

-- Upgrade the first single-exam schema safely if it was run previously.
alter table public.exam_submissions add column if not exists exam_id uuid references public.exams(id) on delete cascade;
alter table public.exam_submissions add column if not exists answers_summary text not null default '';
alter table public.exam_submissions add column if not exists grade numeric(8,2);
alter table public.exam_submissions add column if not exists teacher_feedback text not null default '';
alter table public.exam_submissions add column if not exists reviewed_at timestamptz;
alter table public.exam_submissions drop constraint if exists exam_submissions_student_phone_key;
alter table public.exam_submissions drop constraint if exists exam_submissions_security_warnings_check;
alter table public.exam_submissions add constraint exam_submissions_security_warnings_check check (security_warnings between 0 and 10);
create unique index if not exists exam_submissions_exam_phone_unique
  on public.exam_submissions(exam_id, student_phone) where exam_id is not null;
create index if not exists exam_submissions_exam_created_idx
  on public.exam_submissions(exam_id, created_at desc);
create index if not exists exams_status_created_idx
  on public.exams(status, created_at desc);

create or replace function public.is_exam_teacher()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (select 1 from public.exam_teachers t where t.user_id = auth.uid());
$$;
revoke all on function public.is_exam_teacher() from public;
grant execute on function public.is_exam_teacher() to authenticated;

alter table public.exam_teachers enable row level security;
alter table public.exams enable row level security;
alter table public.exam_submissions enable row level security;

-- Remove policies from earlier iterations before recreating the intended rules.
drop policy if exists "Teachers can read their own teacher registration" on public.exam_teachers;
drop policy if exists "Teachers can view their exam submissions" on public.exam_submissions;
drop policy if exists "Teachers can update grades and feedback" on public.exam_submissions;
drop policy if exists "Students can submit an exam" on public.exam_submissions;
drop policy if exists "Students can read published exams" on public.exams;
drop policy if exists "Teachers can read exams" on public.exams;
drop policy if exists "Teachers can create exams" on public.exams;
drop policy if exists "Teachers can update exams" on public.exams;
drop policy if exists "Teachers can delete exams" on public.exams;

create policy "Teachers can read their own teacher registration"
  on public.exam_teachers for select to authenticated
  using (user_id = auth.uid());

create policy "Students can read published exams"
  on public.exams for select to anon
  using (status = 'published');

create policy "Teachers can read exams"
  on public.exams for select to authenticated
  using (public.is_exam_teacher());

create policy "Teachers can create exams"
  on public.exams for insert to authenticated
  with check (public.is_exam_teacher() and created_by = auth.uid());

create policy "Teachers can update exams"
  on public.exams for update to authenticated
  using (public.is_exam_teacher())
  with check (public.is_exam_teacher());

create policy "Teachers can delete exams"
  on public.exams for delete to authenticated
  using (public.is_exam_teacher());

create policy "Students can submit an exam"
  on public.exam_submissions for insert to anon
  with check (
    exam_id is not null
    and char_length(student_name) between 3 and 180
    and char_length(student_phone) between 7 and 40
    and security_warnings between 0 and 10
    and jsonb_typeof(answers) = 'object'
    and exists (select 1 from public.exams e where e.id = exam_id and e.status = 'published')
  );

create policy "Teachers can view their exam submissions"
  on public.exam_submissions for select to authenticated
  using (public.is_exam_teacher());

create policy "Teachers can update grades and feedback"
  on public.exam_submissions for update to authenticated
  using (public.is_exam_teacher())
  with check (public.is_exam_teacher());

-- Column-level grants stop public students from requesting the private answer_key.
revoke all on public.exam_teachers from anon, authenticated;
revoke all on public.exams from anon, authenticated;
revoke all on public.exam_submissions from anon, authenticated;

grant select (user_id) on public.exam_teachers to authenticated;
grant select (
  id, slug, title, subtitle, course, teacher_label, status,
  open_at, close_at, duration_minutes, max_warnings,
  sections, created_at, updated_at
) on public.exams to anon;
grant select, insert, update, delete on public.exams to authenticated;

grant insert (
  exam_id, student_name, student_phone, security_warnings,
  auto_submitted, answers, answers_summary
) on public.exam_submissions to anon;
grant select on public.exam_submissions to authenticated;
grant update (grade, teacher_feedback, reviewed_at) on public.exam_submissions to authenticated;

-- Students cannot set grades, feedback, review timestamps, or submission timestamps.
create or replace function public.protect_exam_submission_fields()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  new.grade := null;
  new.teacher_feedback := '';
  new.reviewed_at := null;
  new.created_at := now();
  return new;
end;
$$;

drop trigger if exists protect_exam_submission_fields_trigger on public.exam_submissions;
create trigger protect_exam_submission_fields_trigger
before insert on public.exam_submissions
for each row execute function public.protect_exam_submission_fields();

-- After creating your teacher account in Supabase Authentication > Users,
-- copy its User UID and run this as a project owner in SQL Editor:
-- insert into public.exam_teachers (user_id) values ('YOUR_AUTH_USER_UUID');
