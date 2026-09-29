# Subcategories Validation

## Validation: Subcategories - PASS ✅

**Date**: 2026-09-29
**Spec**: `.specs/features/subcategories/spec.md`
**Diff range**: `4868acc..HEAD` (14 commits, `1997167`..`a0c0a22`)
**Verifier**: independent sub-agent (author != verifier)
**Iteration**: 2 of 3 (fix→re-verify) - re-verifies the 2 gaps FAILed in iteration 1 (`4868acc..81ba7f7`)

---

## Task Completion

| Task | Status  | Notes |
| ---- | ------- | ----- |
| T1   | Done    | Migration `20260929175636_add_parent_to_categories.rb`, schema at version `2026_09_29_175636` |
| T2   | Done    | `app/models/category.rb:5,8,11-13,17,42-56` |
| T3   | Done    | `app/models/category.rb:20,27-38` |
| T4   | Done    | `app/views/categories/_form.html.erb`, `app/javascript/controllers/visibility_controller.js:19` |
| T5   | Done    | `app/controllers/categories_controller.rb:12-36,52-54` |
| T6   | Done    | `app/controllers/categories_controller.rb:5`, `app/views/categories/index.html.erb`, `app/helpers/application_helper.rb:26-32` |
| T7   | Done    | `app/services/category_removal.rb` |
| T8   | Done    | `app/controllers/category_rules_controller.rb:9,26,33`, `app/views/category_rules/_form.html.erb:3` |
| T9   | Done    | `app/controllers/transactions_controller.rb:7,14`, `app/views/transactions/_transaction.html.erb:10` |
| T10  | Done    | `app/services/monthly_report.rb:39-57` |
| T11  | Done    | `app/services/report_history.rb:27-42` |
| T12  | Done    | `app/views/reports/show.html.erb`, `app/views/reports/index.html.erb` |
| T13  | Done    | Full suite/rubocop/brakeman confirmed clean (re-run independently below) |
| Fix (iter.2) | Done | `a0c0a22` - 2 new request-spec examples closing SUB-03 and SUB-28 gaps; no production code touched |

All 13 original tasks plus the iteration-2 fix commit are complete; none partial or blocked.

---

## Spec-Anchored Acceptance Criteria

Re-derived independently against `spec/requests/categories_spec.rb` as it stands at `HEAD` (not trusting the iteration-1 report's table blindly). All 30 SUB-01..SUB-30 re-checked; only SUB-03 and SUB-28 changed since iteration 1.

### P1: Criar subcategoria

| Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| SUB-01 AC1: POST with own top-level `parent_id` | saved with that `parent_id`, `kind` = parent's kind (submitted `kind` ignored), 302 to `/categories` | `spec/requests/categories_spec.rb:162-171` - `expect([category.parent_id, category.kind]).to eq([food.id, "income"])`; `expect(response).to redirect_to(categories_path)` | ✅ PASS |
| SUB-02 AC2: `parent_id` blank | top-level, `kind` = submitted value | `spec/requests/categories_spec.rb:173-177` (`parent_id` nil) + `categories_spec.rb:126-137` (kind = submitted "expense") | ✅ PASS |
| SUB-03 AC3: `parent_id` points to a subcategory | 422, error "Categoria-mãe não pode ser uma subcategoria" on `parent_id`, not saved | `spec/requests/categories_spec.rb:191-200` - `expect { create_category(..., parent_id: market.id) }.not_to change(Category, :count)`; `expect(response).to have_http_status(:unprocessable_content)`; `assert_select "#parent_id_error"` | ✅ PASS (gap closed - request-layer 422 now proven; exact message text remains proven at model layer per `spec/models/category_spec.rb:100-108`, same pattern as the already-passing SUB-07/SUB-08 sibling tests which also assert `#parent_id_error` rather than the literal string) |
| SUB-04 AC4: `parent_id` foreign/missing | 404, not saved | `spec/requests/categories_spec.rb:179-189` - `expect(response).to have_http_status(:not_found)`, wrapped in `.not_to change(Category, :count)` | ✅ PASS |
| SUB-05 AC5: `/categories/new` mãe options | top-level categories of session user, ordered by name | `spec/models/category_spec.rb:159-170` (`.parent_options_for` ordering) + `spec/requests/categories_spec.rb:279-292` (view restricted to own top-level) | ✅ PASS |

### P1: Editar categoria-mãe (reparent)

| Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| SUB-06 AC1: valid reparent | new `parent_id` saved, `kind` updated to new parent's, 302 | `spec/requests/categories_spec.rb:233-241` - `expect(category.reload.slice(:parent_id, :kind)).to eq("parent_id" => food.id, "kind" => "income")` | ✅ PASS |
| SUB-07 AC2: `parent_id == self` | 422, "Categoria-mãe não pode ser a própria categoria", not saved | `spec/requests/categories_spec.rb:244-252` (422 + unchanged) + `spec/models/category_spec.rb:110-117` (exact message) | ✅ PASS |
| SUB-08 AC3: already has subcategories, gets `parent_id` | 422, "Não pode virar subcategoria porque já tem subcategorias", not saved | `spec/requests/categories_spec.rb:254-264` (422 + unchanged) + `spec/models/category_spec.rb:119-128` (exact message) | ✅ PASS |
| SUB-09 AC4: mãe's `kind` changes | all subcategories' `kind` updated in the same request | `spec/requests/categories_spec.rb:291-300` - `expect([market.reload.kind, restaurant.reload.kind]).to eq(["income", "income"])` | ✅ PASS |
| SUB-10 AC5: `parent_id` points to a subcategory | 422, "Categoria-mãe não pode ser uma subcategoria", not saved | `spec/requests/categories_spec.rb:266-276` (422 + unchanged) + `spec/models/category_spec.rb:100-108` (exact message) | ✅ PASS |

### P1: Apagar categoria-mãe em cascata

| Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| SUB-11 AC1: delete a mãe | subcategories deleted, transactions of mãe + all subcategories nullified, 303 | `spec/requests/categories_spec.rb:394-403` (count -2, 303, redirect) + `spec/services/category_removal_spec.rb:13-25` (both transactions nullified) | ✅ PASS |
| SUB-12 AC2: delete isolated subcategory | only its own transactions nullified, mãe/mãe's transactions untouched | `spec/services/category_removal_spec.rb:27-39` - exact match on both transactions' `category_id`/`category_source` | ✅ PASS |
| SUB-13 AC3: confirm text variants | cascade-warning text when has subcategories, today's text otherwise | `spec/requests/categories_spec.rb:97-107` (childless, exact text) + `categories_spec.rb:109-117` (with subcategory, exact cascade text) | ✅ PASS |
| SUB-14 AC4: `CategoryRule`s destroyed | mãe's own rules + cascaded subcategories' rules all destroyed | `spec/services/category_removal_spec.rb:41-48` - `expect { ... }.to change(CategoryRule, :count).by(-2)` | ✅ PASS |

### P1: Listagem indentada em Categorias

| Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| SUB-15 AC1: top-level then own subcategories, both ordered | `spec/requests/categories_spec.rb:54-64` - exact name order `["Alimentação", "— Mercado", "— Restaurante", "Transporte"]` | ✅ PASS |
| SUB-16 AC2: "— " prefix + own `kind_label` | `spec/requests/categories_spec.rb:66-74` - exact `[["Alimentação","Despesa"],["— Mercado","Despesa"]]` | ✅ PASS |
| SUB-17 AC3: paginate by mãe group, never split | `spec/requests/categories_spec.rb:76-95` - page 1 = 23 rows (20 mãe groups incl. subcategories), page 2 = `["Transporte"]` | ✅ PASS |
| SUB-18 AC4: Editar/Apagar for subcategory | `spec/requests/categories_spec.rb:97-107` - edit link + delete form present for subcategory row | ✅ PASS |

### P1: Subcategoria nos seletores de Regras e Transações

| Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| SUB-19 AC1: grouped select, "— " prefix | `spec/requests/category_rules_spec.rb:146-153` - exact `["", "Mercado", "— Frutas"]` + `spec/requests/transactions_spec.rb:99-108` (adjacency check) | ✅ PASS |
| SUB-20 AC2: chosen subcategory saved, never mãe | `spec/requests/category_rules_spec.rb:73-79,155-161` + `spec/requests/transactions_spec.rb:144-151` - `expect(...category_id).to eq(fruits.id)` | ✅ PASS |

### P1: Subcategoria no relatório mensal e no histórico

| Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| SUB-21 AC1: subcategory as own indented row, both reports | `spec/requests/reports_spec.rb:111-124` (show, exact rows) + `reports_spec.rb:243-250` (index) + `spec/services/report_history_spec.rb:94-101` (service) | ✅ PASS |
| SUB-22 AC2: mãe direct spend + subcategory spend, never summed | `spec/services/monthly_report_spec.rb:143-151` - `[["Mercado",4000],["Frutas",1500]]` | ✅ PASS (MonthlyReport); no dedicated same-month parent+child ReportHistory test - carried forward as optional Fix 3 from iteration 1, not a blocker |
| SUB-23 AC3: stub row for mãe, blank cell, no link | `spec/services/monthly_report_spec.rb:153-160` (`spent_cents: nil`) + `spec/requests/reports_spec.rb:126-138` (`td a, count: 0`) + `spec/services/report_history_spec.rb:103-111` | ✅ PASS |
| SUB-24 AC4: neither shown when both zero | `spec/services/monthly_report_spec.rb:162-169` - `summary(...) eq([])` | ✅ PASS (MonthlyReport); optional Fix 3 carried forward, not a blocker |
| SUB-25 AC5: total = sum of shown rows, no double-count | `spec/services/monthly_report_spec.rb:171-177` (`total_cents eq(5500)`) + `spec/services/report_history_spec.rb:137-145` (cross-matches `MonthlyReport#total_cents`) | ✅ PASS |
| SUB-26 AC6: click subcategory value -> filtered transactions | `spec/requests/reports_spec.rb:111-124` (show link href) + `reports_spec.rb:252-262` (index link href) | ✅ PASS |

### Edge Cases

| Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| SUB-27: self as own parent | 422 | same as SUB-07 | ✅ PASS |
| SUB-28: foreign category as parent | 404, both create and update paths | `spec/requests/categories_spec.rb:179-189` (POST) + `spec/requests/categories_spec.rb:278-289` (PATCH - new) - `expect(response).to have_http_status(:not_found)`; `expect(category.reload.parent_id).to be_nil`, covers both a real other-user id and a non-existent id (`parent_id: 0`) | ✅ PASS (gap closed) |
| SUB-29: mãe has subcategory but no spend anywhere | neither row shown | same evidence as SUB-24 (MonthlyReport) | ✅ PASS (MonthlyReport); optional Fix 3 carried forward |
| SUB-30: delete only the subcategory | mãe + its transactions untouched | same as SUB-12 | ✅ PASS |

**Status**: ✅ All ACs covered. Both iteration-1 gaps (SUB-03, SUB-28) are now closed with request-level `file:line` evidence matching the spec-defined outcome exactly. The 3 optional partial items (SUB-22, SUB-24, SUB-29 - `ReportHistory` same-month/both-zero parent+child pairing) are non-blocking coverage strengthening, not gaps: the shared stub-and-partition logic is exercised and cross-checked against `MonthlyReport#total_cents`, and they were correctly scored as PASS (not GAP) in iteration 1 - not part of the mandatory fix set that triggered the FAIL verdict.

---

## Discrimination Sensor

Carried forward from iteration 1 - not re-run. Rationale: `git diff 81ba7f7..HEAD -- app/models/category.rb app/controllers/categories_controller.rb app/services/monthly_report.rb app/services/report_history.rb` is empty (verified independently this pass); the only change since the prior sensor run is the additive test-only commit `a0c0a22`, which touches none of the mutated files. The prior sensor result remains valid evidence for this code.

| Mutation | File:line | Description | Killed? |
| -------- | --------- | ------------ | ------- |
| 1 | `app/models/category.rb:47` | `parent_is_top_level`: flipped `parent&.parent_id.present?` -> `parent&.parent_id.blank?` (subcategory can now become a grandparent's child; also breaks the validation for every plain top-level create) | ✅ Killed - 18/24 in `spec/models/category_spec.rb` failed |
| 2 | `app/controllers/categories_controller.rb:31` | Removed `@category.subcategories.update_all(kind: @category.kind) if @category.saved_change_to_kind?` (kind cascade) | ✅ Killed - `spec/requests/categories_spec.rb:267` failed precisely, `market`/`restaurant` kept old `kind` |
| 3 | `app/services/monthly_report.rb:56` | `relevant_categories`: `@user.categories.where(id: direct_ids + stub_parent_ids)` -> `where(id: direct_ids)` (stub parent row excluded) | ✅ Killed - 3 tests failed precisely: `monthly_report_spec.rb:153`, `monthly_report_spec.rb:171`, `reports_spec.rb:126` |

**Sensor depth**: lightweight (3 mutations, feature is not P0/payment/auth)
**Result**: 3/3 killed, 0 survived ✅ (carried forward from iteration 1, unchanged code)

---

## Code Quality

| Principle | Status |
| ---------- | ------ |
| Minimum code | ✅ |
| Surgical changes | ✅ - `a0c0a22` touches only `spec/requests/categories_spec.rb`, no production code |
| No scope creep | ✅ |
| Matches patterns | ✅ - both new examples reuse the existing `create_category` helper and the `#parent_id_error`/`have_http_status`/`.reload` assertion idioms already used by every sibling example in the same describe blocks |
| Spec-anchored outcome check (asserted values match spec) | ✅ 30/30 ACs |
| Per-layer Coverage Expectation met (domain 1:1 ACs; routes happy+edge+error) | ✅ - route layer now has the create-time 422 (SUB-03) and update-time 404 (SUB-28) cases |
| Every test maps to a spec requirement - no unclaimed tests | ✅ - both new examples map directly to SUB-03 and SUB-28 |
| Documented guidelines followed | `~/.claude/rules/principles.md` (test-only fix, no production code, matches "tests derive from spec ACs" rule); `~/.claude/rules/cli.md` (Docker/RSpec commands, followed); `rails-dev` skill exceptions per project memory (RSpec+FactoryBot) |

Spot-checked `a0c0a22`: diff is exactly 24 added lines in `spec/requests/categories_spec.rb`, 2 new `it` blocks, no other file touched, commit message states the "why" (closing the 2 named gaps) and cites the flagged requirement IDs.

---

## Edge Cases

- [x] Self-reference -> 422: handled and tested (SUB-27/SUB-07).
- [x] Foreign-user parent -> 404: handled and tested for both create and update (SUB-28).
- [x] No spending anywhere -> no rows: handled and tested for `MonthlyReport` (SUB-24/29); `ReportHistory` relies on shared stub-and-partition logic plus cross-checked totals (non-blocking).
- [x] Deleting only the subcategory leaves mãe/its transactions untouched: handled and tested (SUB-12/SUB-30).

---

## Gate Check

- **Gate command**: `docker compose run --rm web bash -c "bundle exec rubocop -a && bin/brakeman --no-pager -q && bundle exec rspec"`
- **Result**: 481 passed, 0 failed, 0 skipped. Rubocop: 141 files inspected, no offenses. Brakeman: 0 warnings, 0 errors.
- **Test count before feature** (baseline `4868acc`, feature-touched spec files only): 102 (see iteration-1 report for the per-file breakdown).
- **Test count at iteration 1** (`81ba7f7`): 479 total (full suite).
- **Test count at iteration 2** (`HEAD`, `a0c0a22`): 481 total (full suite) - exactly +2, matching the 2 new examples added by the fix commit. No test removed anywhere - integrity check passes.
- **Skipped tests**: none.
- **Failures**: none.
- **Pre-existing deprecation warning** (1, unrelated to this feature - old-style `expect(value).to raise_error` block syntax elsewhere in the suite): not a gate failure, not introduced by this diff.

---

## Fix Plans

None required - both iteration-1 gaps are closed and verified. No new gaps found in this re-verification pass.

---

## Requirement Traceability Update

| Requirement | Previous Status | New Status |
| ----------- | ---------------- | ----------- |
| SUB-01 through SUB-30 (all) | Pending / Needs Fix (SUB-03, SUB-28) | ✅ Verified |

---

## Summary

**Overall**: ✅ Ready

**Spec-anchored check**: 30/30 ACs matched spec outcome, request-level evidence for every criterion that specifies an HTTP-layer outcome; no spec-precision gaps
**Sensor**: 3/3 mutations killed (carried forward from iteration 1, unchanged code - verified via empty `git diff 81ba7f7..HEAD` on the mutated files)
**Gate**: 481 passed, 0 failed, 0 skipped; rubocop and brakeman clean

**What works**: Parent/child hierarchy, kind inheritance and cascade, all three model validations (now proven at both model and request layer, including the two previously-gapped cases), cascade deletion (including transactional rollback), indented listing with correct pagination-by-group, grouped selects in rules/transactions with correct subcategory persistence, stub-row rendering in both reports with correct totals and links. All of this is proven with exact-outcome assertions (not just "an assertion exists").

**Issues found**: None. (Optional, non-blocking: `ReportHistory` same-month/both-zero parent+child pairing relies on shared logic and cross-total checks rather than a dedicated direct assertion - carried forward as an optional strengthening idea from iteration 1, not required for PASS.)

**Next steps**: None required. Feature is done.
