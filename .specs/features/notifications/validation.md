# Notifications Validation

**Date**: 2026-11-15
**Spec**: `.specs/features/notifications/spec.md`
**Diff range**: `master..feat/notifications` (c627537..a758f6e, 6 commits)
**Verifier**: independent sub-agent (author ≠ verifier)
**Verdict**: PASS

---

## Task Completion

| Task | Status  | Notes |
| ---- | ------- | ----- |
| T1   | ✅ Done | `config/cable.yml`, `config/database.yml`, `spec/initializers/cable_config_spec.rb` |
| T2   | ✅ Done | migration, `Notification`, `User`/`Import` associations, factory |
| T3   | ✅ Done | `ImportNotification`, `_bell` partial, `bell` icon, route |
| T4   | ✅ Done | `Imports::Process` injects `notification:` and calls it when `deletable?` |
| T5   | ✅ Done | layout header + `Notifications::ReadingsController#create` |
| T6   | ✅ Done | `e2e/playwright/e2e/notifications.spec.ts` + scenarios |

---

## Spec-Anchored Acceptance Criteria

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| NOTIF-01 | completed → 1 Notification of owner, linked to import, `read_at` nil | `spec/services/imports/process_spec.rb:464` - `expect(import.reload).to be_completed`; `:465` - `expect(owner_notifications.pluck(:import_id, :read_at)).to eq([ [ import.id, nil ] ])` (owner scoped by `Notification.where(user:)`, decoy of another user at `:459`) | ✅ PASS |
| NOTIF-02 | failed → same | `spec/services/imports/process_spec.rb:473-474` (unrecognized file) and `:482-483` (AI generation failure) - `expect(owner_notifications.pluck(:import_id, :read_at)).to eq([ [ import.id, nil ] ])` | ✅ PASS |
| NOTIF-03 | only one per import (unique index on `import_id`) | `spec/models/notification_spec.rb:10-13` - `raise_error(ActiveRecord::RecordNotUnique)` on raw `insert!` + `expect(...where(import:).count).to eq(1)`; `spec/services/import_notification_spec.rb:23` - called twice → `eq(1)` | ✅ PASS |
| NOTIF-04 | broadcast `replace`, target `notification_bell`, stream `[user, :notifications]`, badge = unread count | `spec/services/import_notification_spec.rb:33` - `capture_turbo_stream_broadcasts([ user, :notifications ])`; `:35` - `eq([ [ "replace", "notification_bell" ] ])`; `:36` - `data-notification-count` `eq("2")` (1 prior unread + new; read one and other user's excluded); `:45` - other user's stream `be_empty`. E2E: `e2e/playwright/e2e/notifications.spec.ts:16` - `expect(badge).toHaveText("1")` without reload (`:17` URL still `/accounts`) | ✅ PASS |
| NOTIF-05 | header button "Notificações", `data-notification-count` = unread; no badge at 0 | `spec/requests/layout_spec.rb:141` - `button[aria-label=?]`, "Notificações"; `:143` - attribute `eq("2")`; `:144` - text `eq("2")` (other user's unread + own read present); `:154` - `[data-notification-count]`, `count: 0` | ✅ PASS |
| NOTIF-06 | 10 most recent, text "Importação de <account_name> concluída/falhou", date `%d/%m/%Y %H:%M`; "Nenhuma notificação" when empty | `spec/requests/layout_spec.rb:168` - `items.size` `eq(10)`; `:169-170` - `eq([ "Importação de XP falhou", "14/11/2026 21:30" ])`; `:171` - `eq("Importação de Nubank concluída")`; `:173` - oldest form `count: 0`; `:182` - `p`, text: "Nenhuma notificação"; AI edge case `spec/models/notification_spec.rb:100` - `eq("Importação de Banco Novo falhou")`; ordering tie `spec/models/notification_spec.rb:57` | ✅ PASS |
| NOTIF-07 | page subscribed to `[user, :notifications]` | `spec/requests/layout_spec.rb:191-192` - `turbo-cable-stream-source[signed-stream-name=?]`, `Turbo::StreamsChannel.signed_stream_name([ user, :notifications ])`; visitor: `:198-199` `count: 0` | ✅ PASS |
| NOTIF-08 | POST own → `read_at` set, 303 to `/imports/:import_id` | `spec/requests/notifications/readings_spec.rb:17` - `have_http_status(:see_other)`; `:18` - `redirect_to(import_path(import))`; `:19` - `read_at` `eq(Time.zone.local(2026, 11, 15, 10, 30))`; `:20` other untouched. E2E: `notifications.spec.ts:22` URL `/imports/<id>`, `:24` badge `toHaveCount(0)` | ✅ PASS |
| NOTIF-09 | other user's → 404, `read_at` nil | `spec/requests/notifications/readings_spec.rb:40` - `have_http_status(:not_found)`; `:41` - `read_at` `be_nil` | ✅ PASS |
| NOTIF-10 | visitor → redirect `/session/new`, `read_at` nil | `spec/requests/notifications/readings_spec.rb:49` - `redirect_to(new_session_path)`; `:50` - `read_at` `be_nil` (spec sets no status code; any 3xx matches spec) | ✅ PASS |
| NOTIF-11 | already read → original `read_at` kept, 303 to import | `spec/requests/notifications/readings_spec.rb:29-31` - `:see_other`, `redirect_to(import_path(import))`, `read_at` `eq(Time.zone.local(2026, 11, 1, 8, 0))`; model `spec/models/notification_spec.rb:78` | ✅ PASS |
| NOTIF-12 | import deleted → its notification deleted | `spec/models/notification_spec.rb:22` - `exists?(notification.id)` `be(false)`; `:23` other `be(true)` | ✅ PASS |
| NOTIF-13 | user deleted → its notifications deleted | `spec/models/notification_spec.rb:32` - `be(false)`; `:33` other `be(true)` | ✅ PASS |
| NOTIF-14 | development uses `solid_cable`, database `cable` (`financial_control_development_cable`) | `spec/initializers/cable_config_spec.rb:11` - `adapter` `eq("solid_cable")`; `:12` - `connects_to.database.writing` `eq("cable")`; `:18-19` - `database.yml` development `cable` includes `"database" => "financial_control_development_cable"` | ✅ PASS |

**Status**: ✅ 14/14 ACs covered, asserted values match spec outcomes. No spec-precision gaps.

---

## Edge Cases

- [x] Reprocessing an import that already has a notification does not create a second: covered at the service level (`spec/services/import_notification_spec.rb:20-24`, `create_or_find_by!`). Not exercised through `Imports::Process` itself (non-blocking; see note 1).
- [x] AI path without account uses `new_account_name`: `spec/models/notification_spec.rb:97-100`; mutant M14b killed.

---

## Gate Check

- **Gate command**: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"`
- **Result**: rubocop clean, brakeman 0 warnings, RSpec 827 examples, 0 failures, 0 pending
- **Playwright**: `docker compose run --rm web bash -c "cd e2e && npx playwright test notifications"` - 1 passed
- **Test count before feature**: 795 (derived: 827 - 32 examples added in the diff)
- **Test count after feature**: 827
- **Delta**: +32 (model 12, service 4, process 4, readings 4, layout 6, initializer 2); no tests deleted or weakened in the diff (`git diff --stat -- spec` = 356 insertions, 0 deletions)
- **Skipped tests**: none
- **Failures**: none
- One deprecation warning comes from `spec/models/import_spec.rb` (outside the diff, pre-existing)

---

## Discrimination Sensor

Scratch: detached `git worktree` at the scratchpad, mounted over `/app` with `docker compose run --rm -v <worktree>:/app web` (mount verified with a marker file). Each mutant applied, targeted specs run, file restored with `git checkout`. Worktree removed with `git worktree remove --force`; real tree `git status --porcelain` = `?? .design/formato-com-ia.md` (matches baseline).

| Mutation | File:line | Description | Killed? |
| -------- | --------- | ----------- | ------- |
| M1 | `app/services/imports/process.rb:24` | removed `notification.call if import.deletable?` | ✅ Killed (4 failures) |
| M2 | `app/services/imports/process.rb:24` | `deletable?` → `completed?` (failed imports not notified) | ✅ Killed (2) |
| M3 | `app/services/import_notification.rb:7` | `create_or_find_by!` → `create!` | ✅ Killed (1) |
| M4 | `app/models/notification.rb:11` | unread count → `user.notifications.count` | ✅ Killed (3) |
| M5 | `app/views/notifications/_bell.html.erb:6` | `unread_count.positive?` → `>= 0` (badge at 0) | ✅ Killed (1) |
| M6 | `app/models/notification.rb:2` | `RECENT_LIMIT` 10 → 11 | ✅ Killed (2) |
| M7 | `app/controllers/notifications/readings_controller.rb:3` | `Current.user.notifications.find` → `Notification.find` | ✅ Killed (1) |
| M8 | `app/models/notification.rb:15` | dropped `unless read?` (overwrites `read_at`) | ✅ Killed (2) |
| M9 | `app/views/layouts/application.html.erb:37` | removed `turbo_stream_from` | ✅ Killed (1) |
| M10 | `app/services/import_notification.rb:18` | stream `[ user, :notifications ]` → `user` | ✅ Killed (2) |
| M11 | `app/views/notifications/_bell.html.erb:22` | date format `%d/%m/%Y %H:%M` → `%d/%m/%Y` | ✅ Killed (1) |
| M12 | `config/cable.yml:2` | development adapter `solid_cable` → `async` | ✅ Killed (1) |
| M13 | `app/controllers/notifications/readings_controller.rb:6` | dropped `status: :see_other` (302) | ✅ Killed (2) |
| M14 | `app/models/notification.rb:20` | completed title `account_name` → `account&.name` | ⚪ Equivalent (a completed import always has an account; excluded from score) |
| M14b | `app/models/notification.rb:22` | failed title `account_name` → `account&.name` | ✅ Killed (1) |
| M15 | `app/models/notification.rb:8` | dropped `id: :desc` tiebreak | ✅ Killed (1) |
| M16 | `app/services/import_notification.rb:8` | removed `broadcast_bell` | ✅ Killed (2) |
| M17 | `app/views/notifications/_bell.html.erb:28` | removed "Nenhuma notificação" text | ✅ Killed (1) |

**Sensor depth**: expanded (17 manual mutations covering every AC branch)
**Result**: 17/17 non-equivalent mutants killed, 0 survived, 1 equivalent - PASS ✅

Not mutated (equivalent by design): `Import has_one :notification, dependent: :delete` and `User has_many :notifications, dependent: :delete_all`. The `on_delete: :cascade` FKs delete the rows anyway, so removing either `dependent` keeps NOTIF-12/13 true.

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ |
| Surgical changes | ✅ (removed the `async` comment block in `cable.yml` because it no longer applies) |
| No scope creep | ✅ |
| Matches patterns | ✅ (injectable collaborator like `importer:`/`generation:`; resource-as-noun `reading` route; `broadcast_replace_to` like `Imports::Process#broadcast`) |
| Spec-anchored outcome check (asserted values match spec) | ✅ |
| Per-layer Coverage Expectation met (domain 1:1 ACs; routes happy+edge+error) | ✅ (request spec covers 303, 404, visitor, idempotency; e2e covers the live badge and click-through) |
| Every test maps to a spec requirement - no unclaimed tests | ✅ ("does not notify while reading" → T4 Done-when; "does not broadcast on another user's stream" → NOTIF-04; "hidden from a visitor" → NOTIF-05/07 WHILE authenticated) |
| Documented guidelines followed: `~/.claude/rules/principles.md`, `~/.claude/rules/cli.md`, rails-dev exceptions in memory, AD-009 | ✅ |

Non-blocking notes:

1. NOTIF-03 re-run is proven at `ImportNotification` level, not through `Imports::Process` (and `Import#start` would refuse a re-run of a finished import). Adequate.
2. `ImportNotification#call` re-broadcasts the bell when the notification already existed. Harmless and idempotent; the spec only requires the broadcast on creation.
3. `Notification.bell_locals` builds view locals in the model and the layout calls it. Small and reused by the layout and the broadcast (one source of truth), so acceptable.
4. NOTIF-14: T1's "db:prepare creates `financial_control_development_cable`" was checked by hand only. No automated check that `db/cable_migrate` / `db/cable_schema.rb` exists (outside the AC text, which the config spec covers).

---

## Requirement Traceability Update

| Requirement | Previous Status | New Status |
| ----------- | --------------- | ---------- |
| NOTIF-01..NOTIF-14 | Implementing | ✅ Verified |

---

## Summary

**Overall**: ✅ Ready

**Spec-anchored check**: 14/14 ACs matched the spec outcome, 0 spec-precision gaps
**Sensor**: 17/17 mutants killed (+1 equivalent excluded)
**Gate**: 827 passed, 0 failed; rubocop and brakeman clean; Playwright 1/1

**What works**: notification created on completed/failed, unique per import, live bell broadcast with an exact unread count, header badge and dropdown (10 newest, exact text and date, empty state), stream subscription, reading endpoint (303, 404, visitor, idempotent), cascade deletes, development solid_cable.

**Issues found**: none blocking.

**Next steps**: update the traceability statuses in spec.md to Verified; optional manual UAT in Docker Compose (two tabs, real import).
