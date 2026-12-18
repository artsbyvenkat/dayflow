# DAYFLOW

Personal productivity, client projects and business system for Android and Windows.
One Flutter codebase, an offline database on each device, and live sync through your own Supabase project.

## Install
Open the repository's **Releases** page and download the newest build:
- **Android:** `DAYFLOW-android.apk`. Open it on your phone and allow installing from this source.
- **Windows:** `DAYFLOW-windows-setup.exe`.

Every push to `main` builds and tests both apps automatically (`.github/workflows/build.yml`).

## Set up sync (once)
1. Create a free project at supabase.com.
2. SQL Editor → New query → paste `supabase/schema.sql` → Run.
3. In DAYFLOW on each device: Settings → paste the Project URL and publishable key → create an account on one device, sign in with it on the other.

## Status
| Phase | Feature | State |
|---|---|---|
| 1 | Schedule engine, automatic timer, weekday/Saturday/Sunday templates, one-day changes | Done |
| 1 | Tasks with estimates, priorities, deadlines, sessions, recurring tasks, next-task picker, overload warning | Done |
| 2 | Offline database + live sync between phone and PC | Done, needs real-device testing |
| 3 | Clients, projects, deliverables, approval statuses, revisions, stages, scope creep | Done |
| 2–4 | Android usage tracking and blocking, Windows background tracking and blocking | Next |
| 4 | Finance, Zoho Invoice, Google Calendar, Gmail, Sheets | Planned |
| 5–6 | Analytics, activity grid, weekly and monthly reviews | Planned |

## Code map
- `lib/core/schedule.dart` – schedule engine (pure Dart, unit tested)
- `lib/data/store.dart` – offline SQLite document store
- `lib/data/sync.dart` – Supabase push, pull and realtime
- `lib/app_state.dart` – app logic (tasks, projects, deliverables)
- `lib/ui/` – screens
