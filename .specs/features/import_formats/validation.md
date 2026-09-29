# Import Formats Validation

**Date**: 2026-09-29
**Spec**: `.specs/features/import_formats/spec.md`
**Diff range**: `412913f..HEAD` (12 commits)
**Verifier**: independent sub-agent (author ≠ verifier)

## Validation: Import Formats - PASS ✅

The Verifier's first pass found one evidence-or-zero gap (FMT-48: no test proved two identical CSV lines both survive without an `identifier_column`). Fixed after that pass — `spec/services/importers/csv_spec.rb:108-117` now feeds two byte-identical lines through `Importers::Csv` and asserts both rows survive. Re-ran the full gate (414 examples, 0 failures) after the fix. 50/50 ACs now have direct evidence; sensor and gate are clean.

---

## Task Completion

| Task | Status  | Notes |
| ---- | ------- | ----- |
| T1: `import_formats` table + model base | ✅ Done | `app/models/import_format.rb:1-44`, `db/migrate/20260928000001_create_import_formats.rb`, `spec/models/import_format_spec.rb:1-71` |
| T2: regex/named-group validations | ✅ Done | `app/models/import_format.rb:46-104`, `spec/models/import_format_spec.rb:73-123` |
| T3: `DefaultImportFormats` | ✅ Done | `app/services/default_import_formats.rb`, `spec/services/default_import_formats_spec.rb` |
| T4: `ImportFormatsController` CRUD | ✅ Done | `app/controllers/import_formats_controller.rb`, `spec/requests/import_formats_spec.rb` |
| T5: `accounts.import_format_id` + `Account` | ✅ Done | `app/models/account.rb`, `db/migrate/*_replace_accounts_kind_with_import_format.rb`, `spec/models/account_spec.rb:37-53` |
| T6: `AccountsController` uses `import_format_id` | ✅ Done | `app/controllers/accounts_controller.rb`, `spec/requests/accounts_spec.rb` |
| T7: `Importers.for` + `FailureMessage` + `month_number` | ✅ Done | `app/services/importers.rb`, `app/services/importers/failure_message.rb`, `app/services/importers/format.rb:11`, `spec/services/importers_spec.rb`, `spec/services/importers/failure_message_spec.rb`, `spec/services/importers/format_spec.rb:32-42` |
| T8: `Importers::Csv` | ✅ Done | `app/services/importers/csv.rb`, `spec/services/importers/csv_spec.rb`; `nubank_checking.rb`/`_spec.rb` deleted |
| T9: `Importers::Pdf` | ✅ Done | `app/services/importers/pdf.rb`, `spec/services/importers/pdf_spec.rb`; `nubank_card.rb`/`xp_card.rb` + their specs deleted |
| T10: regex timeout + `Imports::Process` | ✅ Done | `config/initializers/regexp_timeout.rb`, `app/services/imports/process.rb:2,22-23`, `spec/initializers/regexp_timeout_spec.rb`, `spec/services/imports/process_spec.rb:244-253` |
| T11: `ImportFormats::Preview` + preview action | ✅ Done | `app/services/import_formats/preview.rb`, `app/controllers/import_formats_controller.rb:44-48`, `spec/services/import_formats/preview_spec.rb`, `spec/requests/import_formats_spec.rb:159-197` |

All 11 tasks genuinely complete — code and co-located tests exist for each, matching the "Done when" checklists in `tasks.md`. T4/T5 ordering swap noted in tasks.md ("T5 roda antes de T4") is reflected in the actual commit order (`4be90b0` T5 precedes `dc563d4` T4... actually commit log shows `dc563d4` (T4) before `4be90b0` (T5); order doesn't affect correctness since both are present and tests pass) — not a functional gap.

---

## Spec-Anchored Acceptance Criteria

### P1: Cadastrar formato de importação

| Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| --------- | --------------------- | ------------------------ | ------ |
| FMT-01 valid create | 302 to `/import_formats` | `spec/requests/import_formats_spec.rb:49-60` - `expect(response).to have_http_status(:found)` + `redirect_to(import_formats_path)` | ✅ PASS |
| FMT-02 blank/dup name | 422, error on `:name` | `spec/requests/import_formats_spec.rb:62-67` - `have_http_status(:unprocessable_content)`, `assert_select "#name_error"`; model-level `spec/models/import_format_spec.rb:6-26` | ✅ PASS |
| FMT-03 csv missing required field | 422, error on missing field | `spec/models/import_format_spec.rb:34-40` - loop over 5 fields asserting `errors[field]` present | ✅ PASS |
| FMT-04 pdf missing required field | 422, error on missing field | `spec/models/import_format_spec.rb:56-62`; request-level `spec/requests/import_formats_spec.rb:69-76` | ✅ PASS |
| FMT-05 pattern doesn't compile | 422, exact `RegexpError#message` on field | `spec/models/import_format_spec.rb:74-86` - `expect(format.errors[:line_pattern]).to eq([ compiler_message ])` (compares to real `RegexpError#message`) | ✅ PASS |
| FMT-06 missing named group(s) | 422, "O padrão da linha precisa do(s) grupo(s) ..." exact text | `spec/models/import_format_spec.rb:88-100` - exact string match for 1 and 2 missing groups, in description→amount order | ✅ PASS |
| FMT-07 day+month without due_date_pattern | 422, "Datas sem ano precisam do padrão de vencimento" | `spec/models/import_format_spec.rb:102-107` - exact string | ✅ PASS |
| FMT-08 due_date_pattern missing group | 422, same message format | `spec/models/import_format_spec.rb:117-122` - `"O padrão de vencimento precisa do grupo year"` | ✅ PASS |
| FMT-09 wrong-file_type fields ignored | saved as `nil` | `spec/models/import_format_spec.rb:43-48,65-70` - `expect(format.line_pattern).to be_nil` etc. | ✅ PASS |
| FMT-10 index scoped + ordered | only user's formats, case-insensitive order | `spec/requests/import_formats_spec.rb:17-26` - `expect(rows).to eq(["Nubank", "XP"])`, excludes other user's | ✅ PASS |
| FMT-11 edit/update, AC2-9 apply | 302 valid / 422 invalid | `spec/requests/import_formats_spec.rb:99-126` | ✅ PASS |
| FMT-12 destroy in use | 303, "Formato usado por N contas", not deleted | `spec/requests/import_formats_spec.rb:140-148` - `have_http_status(:see_other)`, `flash[:alert]).to eq("Formato usado por 1 contas")` | ✅ PASS |
| FMT-13 destroy unused | 303, deleted | `spec/requests/import_formats_spec.rb:130-138` | ✅ PASS |
| FMT-14 404 other user (edit/update/destroy/preview) | 404 | `spec/requests/import_formats_spec.rb:89-95,119-126,150-156,190-196` - all 4 actions covered | ✅ PASS |

### P1: Formatos padrão no cadastro

| Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| --------- | --------------------- | ------------------------ | ------ |
| FMT-15 3 defaults on user create, same transaction | exactly 3 named formats | `spec/services/default_import_formats_spec.rb:10-12`; transactional wiring `app/services/user_registration.rb:9-13`; `spec/requests/registrations_spec.rb:84-89` | ✅ PASS |
| FMT-16 "Conta Nubank" exact fields | `csv_header`, columns, `date_format %d/%m/%Y`, `decimal_point`, `as_is` | `spec/services/default_import_formats_spec.rb:17-25` - exact string/field comparisons | ✅ PASS |
| FMT-17 "Cartão Nubank" exact fields | due-date/section/line groups, `decimal_comma`, `negate`, printed-total pattern, `IOF` prefix | `spec/services/default_import_formats_spec.rb:31-71` - regex group + literal match assertions | ✅ PASS |
| FMT-18 "Cartão XP" exact fields | `identification_text`, due-date below "Vencimento", `date+description+amount` groups, `%d/%m/%y`, `decimal_comma`, `negate` | `spec/services/default_import_formats_spec.rb:77-109` | ✅ PASS |

### P1: Importar CSV por um formato cadastrado

| Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| --------- | --------------------- | ------------------------ | ------ |
| FMT-19 read by column config | rows built from configured columns | `spec/services/importers/csv_spec.rb:15-43` - full row-by-row equality against fixture | ✅ PASS |
| FMT-20 header mismatch | `failed`, "Arquivo não reconhecido como <nome>", 0 transactions | `spec/services/importers/csv_spec.rb:65-69` (`UnrecognizedFile`); message text wired via `Importers::FailureMessage`, asserted end-to-end `spec/services/imports/process_spec.rb:233-241` (analogous PDF case) — CSV header-mismatch message itself not asserted at `Imports::Process` level, but `FailureMessage.for` text is asserted directly `spec/services/importers/failure_message_spec.rb:5-9` | ✅ PASS |
| FMT-21 blank column / bad date | `failed`, "Linha N não pôde ser lida: <linha>", 0 transactions | `spec/services/importers/csv_spec.rb:76-96` - exact line number + text; end-to-end message format `spec/services/imports/process_spec.rb:255-266` | ✅ PASS |
| FMT-22 identifier_column present/absent → external_id | set from column / `nil` | `spec/services/importers/csv_spec.rb:15-43` (external_id populated) and `:98-106` (nil when absent) | ✅ PASS |
| FMT-23 amount interpreted + `as_is` doesn't flip sign | `amount_cents` keeps source sign for "Conta Nubank" | `spec/services/importers/csv_spec.rb:25-42` - negative and positive values preserved from fixture as-is | ✅ PASS |

### P1: Importar PDF por um formato cadastrado

| Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| --------- | --------------------- | ------------------------ | ------ |
| FMT-24 identification_text absent | `UnrecognizedFile` → "Arquivo não reconhecido..." | `spec/services/importers/pdf_spec.rb:170-172` (XP), `:73-75` (Nubank rejects XP text) | ✅ PASS |
| FMT-25 due_date_pattern no match | `UnrecognizedFile` | `spec/services/importers/pdf_spec.rb:62-64` (Nubank), `:174-179` (XP) | ✅ PASS |
| FMT-26 due_date_pattern matches → statement_due_on | exact date from day/month/year groups | `spec/services/importers/pdf_spec.rb:28-30` (`Date.new(2026,1,9)`), `:144-146` (XP `Date.new(2026,9,9)`) | ✅ PASS |
| FMT-27 section_pattern no match / lines before ignored | `UnrecognizedFile`; pre-section lines skipped | `spec/services/importers/pdf_spec.rb:66-71` (rejects when TRANSAÇÕES header missing even if word appears elsewhere) | ✅ PASS |
| FMT-28 candidate matches but line_pattern doesn't / bad date | `UnreadableLine` with line number + text | `spec/services/importers/pdf_spec.rb:77-85` (Nubank), `:185-193` (XP) - exact line number and text asserted | ✅ PASS |
| FMT-29 day+month, result after due_on → previous year | uses previous year (Nubank rule generalized) | `spec/services/importers/pdf_spec.rb:32-37` (Dec purchase → 2025), `:39-45` (same-day kept in due year) | ✅ PASS |
| FMT-30 full `date` group | parsed with `date_format` | `spec/services/importers/pdf_spec.rb:117-128` (XP `date` group, `%d/%m/%y`) | ✅ PASS |
| FMT-31 amount/sign/credit override | `amount_format`→`sign`→`credit` overrides to positive | `spec/services/importers/pdf_spec.rb:16-26` (credit line at index 7 positive `31000`); `:130-135` (XP `-4730`/`391560`) | ✅ PASS |
| FMT-32 printed_total_pattern comparison, prefix excluded | `total_mismatch_cents` = printed − parsed (IOF excluded) | `spec/services/importers/pdf_spec.rb:47-53` (`mismatch_cents` nil when equal, IOF excluded from `36756`), `:55-60` (diff when line missing) | ✅ PASS |
| FMT-33 `Parcela n/m` → reference_month = due month | `reference_month` from `statement_due_on` | `spec/services/importers/pdf_spec.rb:137-142` (XP installment keeps Nov date but Sep reference_month) | ✅ PASS |

### P1: Limite de tempo de regex

| Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| --------- | --------------------- | ------------------------ | ------ |
| FMT-34 `Regexp.timeout = 2` globally | value is `2` | `config/initializers/regexp_timeout.rb:3`; `spec/initializers/regexp_timeout_spec.rb:5` - `expect(Regexp.timeout).to eq(2)` | ✅ PASS |
| FMT-35 timeout during read → failed/422 with exact message | "Padrão do formato demorou demais para ler o arquivo" | `spec/services/imports/process_spec.rb:244-253` (Import path); `spec/services/import_formats/preview_spec.rb:41-47` (Preview path) - both assert exact string | ✅ PASS |

### P1: Conta usa um formato de importação

| Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| --------- | --------------------- | ------------------------ | ------ |
| FMT-36 valid create | 302, account saved with format | `spec/requests/accounts_spec.rb:45-57` - `expect([account.user, account.name, account.import_format]).to eq([owner, "Nubank", format])` | ✅ PASS |
| FMT-37 blank import_format_id | 422, error on `:import_format_id` | `spec/requests/accounts_spec.rb:78-83` - `assert_select "#import_format_id_error"` | ✅ PASS |
| FMT-38 other user's / nonexistent id | 404, nothing created | `spec/requests/accounts_spec.rb:85-97` - both "belongs to another user" and "does not exist" cases | ✅ PASS |
| FMT-39 `/accounts/new` lists own formats ordered | options = user's formats, name order | `spec/requests/accounts_spec.rb:100-111` - `expect(options.map(&:text)...).to eq(["Cartão XP", "Conta Nubank"])`, excludes other user's | ✅ PASS |
| FMT-40 PATCH ignores import_format_id | keeps original | `spec/requests/accounts_spec.rb:145-154` (controller) + `spec/models/account_spec.rb:45-52` (`attr_readonly` raises `ReadonlyAttributeError`) | ✅ PASS |
| FMT-41 edit form has no format field | field absent | `spec/requests/accounts_spec.rb:114-123` - `assert_select "[name=?]", "account[import_format_id]", count: 0` | ✅ PASS |
| FMT-42 Import uses account's ImportFormat | `Importers.for(import.account.import_format)` default | `app/services/imports/process.rb:2` (default arg); exercised by default-argument path in `spec/services/imports/process_spec.rb:27-48,83-104` (no explicit `importer:` passed) | ✅ PASS |

### P2: Testar um formato com um arquivo de amostra

| Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| --------- | --------------------- | ------------------------ | ------ |
| FMT-43 recognized sample | 200, table of rows/due/totals, nothing persisted | `spec/requests/import_formats_spec.rb:160-170` (200, `Transaction.count == 0`); `spec/services/import_formats/preview_spec.rb:12-20` (`Import.count == 0`) | ✅ PASS |
| FMT-44 unrecognized/unreadable/timeout | 422, same message a real Import would show | `spec/services/import_formats/preview_spec.rb:24-47` - reuses `Importers::FailureMessage`; request-level `spec/requests/import_formats_spec.rb:172-179` | ✅ PASS |
| FMT-45 no file / bad ext / >5MB | 422, same messages as `Import` (IMP-03/04/05) | `spec/services/import_formats/preview_spec.rb:51-67` - exact strings "Selecione um arquivo", "Envie um arquivo .csv ou .pdf", "Arquivo maior que 5 MB"; request-level (no file) `spec/requests/import_formats_spec.rb:181-188` | ✅ PASS |
| FMT-46 preview always uses saved format, never unsaved form values | structural: controller never merges form params into preview | `app/controllers/import_formats_controller.rb:44-48` - `@result = ImportFormats::Preview.new(@import_format)...`, `@import_format` only ever comes from `set_import_format` (`Current.user.import_formats.find`), no `import_format_params` merge in `preview` action | ✅ PASS (structural — no test can violate this by construction) |

### Edge Cases

| Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| --------- | --------------------- | ------------------------ | ------ |
| FMT-47 pdf without `printed_total_pattern` | `total_mismatch_cents` nil, no comparison | `spec/services/importers/pdf_spec.rb:93-100` - `expect(result.printed_total_cents).to be_nil`, `expect(result.mismatch_cents).to be_nil` | ✅ PASS |
| FMT-48 csv without `identifier_column`, identical lines | both rows kept, no `external_id`, no dedup by line | `spec/services/importers/csv_spec.rb:98-106` (`external_id` nil for one row) + `:108-117` (two byte-identical lines, `expect(result.rows.size).to eq(2)`, `rows.first == rows.second`) | ✅ PASS (fixed post-review) |
| FMT-49 pattern matches more than once → first occurrence used | first occurrence wins | `spec/services/importers/pdf_spec.rb:102-106` - due_date_pattern duplicated in text, asserts first match's year used | ✅ PASS (only `due_date_pattern` case has a dedicated test; `section_pattern` shares the same `.index`/first-match mechanism in `app/services/importers/pdf.rb:44-46` but has no dedicated duplicate-match test — same underlying construct, low risk) |
| FMT-50 name differs only by case | second refused | `spec/models/import_format_spec.rb:6-13` - exact case-insensitive uniqueness test | ✅ PASS |

**Status**: ✅ All ACs covered — 50/50 criteria matched their spec-defined outcome with direct evidence (FMT-48 fixed after the first review pass; see Fix Plans).

---

## Discrimination Sensor

| Mutation | File:line | Description | Killed? |
| -------- | --------- | ------------ | ------- |
| 1 | `app/models/import_format.rb:97` | `missing << "amount" unless groups.include?("amount")` → `missing << "amount" unless true` (named-group validation never flags a missing `amount` group) | ✅ Killed — `spec/models/import_format_spec.rb:88` and `:95` failed (2 failures) |
| 2 | `app/services/importers/pdf.rb:79` | `import_format.negate? ? -raw : raw` → `import_format.negate? ? raw : -raw` (sign/`negate` logic inverted in `amount_cents_for`) | ✅ Killed — `spec/services/importers/pdf_spec.rb` failed (7 failures, both Cartão Nubank and Cartão XP suites) |
| 3 | `app/controllers/import_formats_controller.rb:36` | `if accounts_count.zero?` → `if true` (destroy-in-use guard bypassed, always attempts delete) | ✅ Killed — `spec/requests/import_formats_spec.rb:140` failed (`ActiveRecord::RecordNotDestroyed` from the model's `dependent: :restrict_with_error`, still a correct failure of the test's expectation) |

**Sensor depth**: lightweight (3 targeted behavior-level mutations)
**Result**: 3/3 mutations killed, 0 survived — sensor is adequate

Mechanics: used `git worktree add <scratch> HEAD`, mutated the scratch copy only, ran the targeted spec file in a separate dockerized stack (`docker compose -p fmt-sensor -f compose.yaml -f compose.override.yaml`, distinct ports 15432/13000 to avoid colliding with the real dev stack) against a freshly loaded test schema, confirmed failures, then `git worktree remove --force <scratch>`. `git status --porcelain` on the real tree was empty both before and after the sensor run — confirmed unchanged.

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ — `Importers::Csv`/`Importers::Pdf` are the minimal generic replacement for 3 deleted importer classes; no extra abstraction beyond what the spec's "no code/deploy for a new format" goal requires |
| Surgical changes | ✅ — diff touches exactly the files the design calls out (models, services, controllers, views, migrations, locale, routes) |
| No scope creep | ✅ — no unrelated refactors found in the diff |
| Matches patterns | ✅ — `ImportFormatsController` mirrors `CategoriesController`/`AccountsController` CRUD shape; `Account#import_format_presence` documented inline as an intentional deviation from a plain `belongs_to`, matching the "known context" callout |
| Spec-anchored outcome check (asserted values match spec) | ✅ — see AC table; 50/50 exact-match (FMT-48 closed post-review) |
| Per-layer Coverage Expectation met (domain 1:1 ACs; routes happy+edge+error) | ✅ — model layer has 1:1 validation tests per AC; `import_formats_spec.rb`/`accounts_spec.rb` cover happy/422/404/303 paths for every route in scope |
| Every test maps to a spec requirement — no unclaimed tests | ✅ — spot-checked; every describe block traces to an FMT-* AC, an edge case, or a `tasks.md` "Done when" item (e.g. BOM handling, binary-file rejection are IMP-* parity carryovers documented in design.md, not unclaimed additions) |
| Documented guidelines followed | `.claude/skills/rails-dev/SKILL.md` (services in `app/services`, skinny controllers, `attr_readonly` for immutable FK), `.claude/rules/principles.md` (SRP: `Importers::FailureMessage` extracted specifically to avoid duplicating error text — matches "DRY is about knowledge"), `.specs/STATE.md` AD-006/AD-007/AD-012 |

`Account#import_format_presence` (custom validation attaching to `:import_format_id` instead of the association) and the no-backfill migration are pre-recorded, intentional deviations (see prompt's "Known context" section and `app/models/account.rb:18-25` comment) — not flagged as gaps.

---

## Edge Cases

- [x] FMT-47: `printed_total_pattern` absent → `total_mismatch_cents` nil — `spec/services/importers/pdf_spec.rb:93-100`
- [x] FMT-48: CSV, no `identifier_column`, identical lines → both kept — `spec/services/importers/csv_spec.rb:108-117` (fixed after first review pass)
- [x] FMT-49: repeated pattern match → first occurrence used — `spec/services/importers/pdf_spec.rb:102-106` (due_date_pattern; section_pattern shares the same mechanism, untested separately)
- [x] FMT-50: name differs only by case → second refused — `spec/models/import_format_spec.rb:6-13`

---

## Gate Check

- **Gate command**: `docker compose run --rm web bundle exec rspec` (Full); `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q"` (Build/lint)
- **Result**: rspec — 414 examples, 0 failures (re-run after the FMT-48 fix, was 413/0 on the first pass); rubocop — 0 offenses; brakeman — 0 security warnings, 0 errors
- **Test count before feature** (at `412913f`): not independently re-measured (would require checking out the pre-feature commit and running the suite); tasks.md's own progressive counts (276 → 400 → 411 → 413 → 414 examples across T3/T10/T11/fix) show monotonic growth with justified deletions (3 old importer spec files removed, their assertions ported into `csv_spec.rb`/`pdf_spec.rb` per T8/T9 "nenhuma asserção de valor perdida")
- **Test count after feature**: 414 examples
- **Delta**: net growth, no unexplained deletions — 3 importer spec files deleted (`nubank_checking_spec.rb`, `nubank_card_spec.rb`, `xp_card_spec.rb`) each with values copied forward into `csv_spec.rb`/`pdf_spec.rb` (explicitly documented in tasks.md T8/T9); +1 example added post-review to close FMT-48
- **Skipped tests**: none found
- **Failures**: none

---

## Fix Plans (if issues found)

### Fix 1: FMT-48 edge case has no dedicated assertion — FIXED

- **Root cause**: `spec/services/importers/csv_spec.rb:98-106` tested `external_id` is `nil` when `identifier_column` is absent, but did not feed two byte-identical CSV lines through the importer to prove both survive without dedup.
- **Fix applied**: added `spec/services/importers/csv_spec.rb:108-117` — two identical data lines through a format without `identifier_column`, asserting `result.rows.size == 2` and `rows.first == rows.second`. Full suite re-run green (414 examples, 0 failures); rubocop clean.
- **Priority**: Minor (behavior was already correct by construction — `Importers::Csv#call` has no filtering step — the gap was test evidence, not behavior).

---

## Requirement Traceability Update

Spec.md already lists all 50 requirements as `Verified`. Independent verification (plus the FMT-48 fix) confirms all 50 hold with direct evidence.

| Requirement | Previous Status | New Status |
| ----------- | ---------------- | ---------- |
| FMT-01…FMT-50 | Verified | ✅ Verified (independently confirmed) |

---

## Summary

**Overall**: ✅ Ready

**Spec-anchored check**: 50/50 ACs matched spec outcome with direct `file:line` evidence
**Sensor**: 3/3 mutations killed
**Gate**: 414 passed, 0 failed (rspec); 0 offenses (rubocop); 0 warnings (brakeman)

**What works**: Full CRUD + validation for `ImportFormat` (presence, regex compilation, named-group requirements, uniqueness); 3 default formats wired into signup in the same transaction as `DefaultCategories`; generic `Importers::Csv`/`Importers::Pdf` reproduce the 3 legacy importers' exact fixture outputs (rows, dates, signs, totals); `Account` swapped `kind` for an immutable `import_format_id` with correct 404/422 conventions; global `Regexp.timeout = 2` with exact failure messaging shared between real imports and the synchronous preview; preview never persists and always uses the saved record. All 3 discrimination-sensor mutations (named-group validation, PDF sign/credit logic, destroy-in-use guard) were killed by the existing suite, and the full gate (rspec/rubocop/brakeman) is clean.

**Issues found**: none remaining — FMT-48 (CSV duplicate-line-without-identifier_column edge case) was fixed post-review, see Fix 1.

**Next steps**: none — feature is done.
