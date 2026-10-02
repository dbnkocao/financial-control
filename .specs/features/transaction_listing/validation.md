# Validation Report: transaction_listing

## Validation: transaction_listing - PASS

**Date**: 2026-10-01
**Spec**: `.specs/features/transaction_listing/spec.md`
**Diff range**: `3fe8fe9^..0a3a179` (9 commits: 3fe8fe9, 990ea1b, 8dcc3c0, 8825ef9, ae265cf, 1d7268b, c9044fd, b241930, 0a3a179)
**Verifier**: independent sub-agent (author != verifier), iteration 2 of 3

The previous FAIL had one real surviving mutant (M24): the pagination links dropped `category_id`, `from`, `to`, `uncategorized` and `month` without any test failing. Commit 0a3a179 now compares the whole query of the `rel=next` link. M24 was re-run in a scratch worktree and is killed. Two narrower variants that drop only one param (only `month`, only `uncategorized`) are also killed. The two new Assumptions rows (SP-3 and SP-4 from the first pass) are pinned by tests, and a mutant that flips each choice is killed. The gate is green: 542 examples with 0 failures, rubocop clean, and brakeman reports 0 warnings.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1 Aviso de importação | ✅ Done | `app/controllers/imports_controller.rb:19` |
| T2 Ícone e favicon.ico | ✅ Done | `public/icon.svg`, `public/icon.png`, `public/favicon.ico` |
| T3 Link do favicon | ✅ Done | `app/views/layouts/application.html.erb:14` |
| T4 Migração unaccent | ✅ Done | `db/migrate/20261001000001_enable_unaccent_extension.rb` |
| T5 `Category#self_and_subcategory_ids` | ✅ Done | `app/models/category.rb:37` |
| T6 Scopes de filtro | ✅ Done | `app/models/transaction.rb:11-33` |
| T7 Controller | ✅ Done | `app/controllers/transactions_controller.rb` |
| T8 Formulário / estado vazio | ✅ Done | `app/views/transactions/index.html.erb` (deviation: `filtering` is computed in the view, now pinned as an assumption) |
| Fix 1 (iteration 1) | ✅ Done | `spec/requests/transactions_spec.rb:267-287` (commit 0a3a179) |

---

## Spec-Anchored Acceptance Criteria

Test paths: `R` = `spec/requests/transactions_spec.rb`, `TM` = `spec/models/transaction_spec.rb`. Line numbers are at HEAD `0a3a179`.

### P1: Filtrar transações

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| 1 | GET form with Categoria, Conta, Descrição, De, Até, Por página, a "Filtrar" button and a "Limpar filtros" link | `spec/requests/transactions_spec.rb:312` `assert_select "form[method=get][action=?]", transactions_path`; exact label texts at :313-318; inputs at :319-321; `input[type=submit][value=Filtrar]` at :322; `a[href=?] ... text: "Limpar filtros"` at :323; select options at :345-346 | ✅ PASS |
| 2 | "uber" finds "UBER TRIP", ignoring case | `spec/requests/transactions_spec.rb:103` `expect(descriptions).to eq([ "UBER TRIP" ])`; `spec/models/transaction_spec.rb:153` | ✅ PASS |
| 3 | Accents ignored both ways | `spec/models/transaction_spec.rb:160-161` `contain_exactly("CAFÉ DA ESQUINA", "CAFE CENTRAL")`; request `spec/requests/transactions_spec.rb:106` | ✅ PASS |
| 4 | `%` and `_` are literal | `spec/models/transaction_spec.rb:170` `eq([ "DESCONTO 50% LOJA" ])`, :171 `eq([ "a_c" ])` | ✅ PASS |
| 5 | A blank or whitespace description is ignored | `spec/requests/transactions_spec.rb:115` `contain_exactly("UBER TRIP", "Padaria")`; `spec/models/transaction_spec.rb:184` | ✅ PASS |
| 6 | Only the given account | `spec/requests/transactions_spec.rb:124` `eq([ "XP COMPRA" ])` | ✅ PASS |
| 7 | Parent category includes its subcategories | `spec/requests/transactions_spec.rb:133` `contain_exactly("NO PAI", "NA SUB")`; `spec/models/category_spec.rb:194` | ✅ PASS |
| 8 | A subcategory lists only itself | `spec/requests/transactions_spec.rb:136` `eq([ "NA SUB" ])` | ✅ PASS |
| 9 | Another user's or a missing account/category gives 200 and an empty list | `spec/requests/transactions_spec.rb:163-164` `have_http_status(:ok)` + `rows` `be_empty` | ✅ PASS |
| 10 | `occurred_on >= from` | `spec/requests/transactions_spec.rb:191` `eq([ "DIA 20", "DIA 10" ])`; `spec/models/transaction_spec.rb:216` | ✅ PASS |
| 11 | `occurred_on <= to` | `spec/requests/transactions_spec.rb:194` `eq([ "DIA 10", "DIA 01" ])`; `spec/models/transaction_spec.rb:220` | ✅ PASS |
| 12 | An invalid `from` or `to` is ignored | `spec/requests/transactions_spec.rb:204` `eq([ "DIA 10" ])`; `spec/models/transaction_spec.rb:242` `all(be_nil)` | ✅ PASS |
| 13 | `from` after `to` gives 200 and an empty list | `spec/requests/transactions_spec.rb:207-208` | ✅ PASS |
| 14 | All filters are ANDed, including `uncategorized` and `month` | `spec/requests/transactions_spec.rb:222` `eq([ "UBER MATCH" ])`; `spec/models/transaction_spec.rb:270` | ✅ PASS |
| 15 | The form keeps the filtered values | `spec/requests/transactions_spec.rb:375-379` (`option[selected][value=?]`, `input#description[value=?]`, `input#from`, `input#to`); hidden `month`/`uncategorized` at :387-388 | ✅ PASS |
| 16 | An active filter with zero matches shows "Nenhuma transação encontrada para os filtros" plus "Limpar filtros" | `spec/requests/transactions_spec.rb:436-437` exact text + `a[href=?] transactions_path`; an invalid but filled `from` counts as active at :419 (new assumption); a blank description is not active at :471 | ✅ PASS |
| 17 | "Limpar filtros" goes to `/transactions` and keeps `uncategorized=1` | `spec/requests/transactions_spec.rb:323`, :405 `transactions_path(uncategorized: 1)`; drops `month`/`per_page` at :413 `form a[href=?]`, `transactions_path` (new assumption) | ✅ PASS |
| 18 | Another user's transactions are never listed | `spec/requests/transactions_spec.rb:178-182` | ✅ PASS |
| 19 | Order: `occurred_on` desc, then `id` desc | `spec/requests/transactions_spec.rb:232`; `spec/models/transaction_spec.rb:278` | ✅ PASS |

### P1: Escolher registros por página

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| 1 | Exactly 10, 20, 50 and 100 | `spec/requests/transactions_spec.rb:354` `eq([ "10", "20", "50", "100" ])` | ✅ PASS |
| 2 | At most N rows, with N selected | `spec/requests/transactions_spec.rb:245` `eq(10 => 10, 20 => 20, 50 => 50, 100 => 100)`; selection at :363 (50) and :356 (20) | ✅ PASS |
| 3 | Missing / `7` / `abc` / `1000` gives 20 rows with 20 selected | `spec/requests/transactions_spec.rb:254` `eq([ 20, 20, 20, 20, 20 ])`; selection at :356 and :366 | ✅ PASS |
| 4 | Pagination links keep `per_page` and **every** active filter | `spec/requests/transactions_spec.rb:277` `expect(Rack::Utils.parse_nested_query(URI(href).query)).to eq(filters.merge("page" => "2"))` with `category_id`, `account_id`, `description`, `from`, `to`, `month` and `per_page` all set; `uncategorized` at :286 `eq("uncategorized" => "1", "per_page" => "10", "page" => "2")` | ✅ PASS (previous gap closed; M24, M24a and M24b killed) |
| 5 | Submitting the form shows page 1 | `spec/requests/transactions_spec.rb:427` `form[method=get] input[name=page]` `count: 0` | ✅ PASS |

### P2: Avisar processamento em segundo plano

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| 1 | 302 to the import page with the exact notice | `spec/requests/imports_spec.rb:239-240`, :246 `flash[:notice]` `eq("Importação recebida. Ela será processada em segundo plano.")`, :248 | ✅ PASS |
| 2 | Invalid import gives 422 and no notice | `spec/requests/imports_spec.rb:254-256` | ✅ PASS |

### P3: Ícone próprio do app

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| 1 | SVG: rounded square `#047857`, white "$", no red circle | `spec/requests/app_icon_spec.rb:7-11` | ⚠️ PASS, precision gap SP-1 |
| 2 | `/favicon.ico` is 200, an ICO with 16/32/48 | `spec/requests/app_icon_spec.rb:25-30` | ✅ PASS |
| 3 | `/icon.png` is 200, a 512×512 PNG of the same drawing | `spec/requests/app_icon_spec.rb:17-19` | ⚠️ PASS, precision gap SP-2 |
| 4 | `<link rel="icon" href="/favicon.ico" sizes="any">`, keeping the png, svg and apple-touch links | `spec/requests/layout_spec.rb:15-21` | ✅ PASS |

### Edge Cases

| Edge case | `file:line` + assertion | Result |
| --------- | ----------------------- | ------ |
| `page` past the end: filters message with filters, plain message without | `spec/requests/transactions_spec.rb:447`, :465; 200 + empty at :298-299 | ✅ PASS |
| Parent category without subcategories | `spec/requests/transactions_spec.rb:146` `eq([ "CINEMA" ])` | ✅ PASS |
| `from` == `to` | `spec/requests/transactions_spec.rb:197` `eq([ "DIA 10" ])` | ✅ PASS |

### New Assumptions (commit 0a3a179)

| Assumption | Pinned by | Asserted outcome | Mutant |
| ---------- | --------- | ---------------- | ------ |
| An invalid `from`/`to` is ignored in the query but still counts as a filled filter, so an empty list shows "Nenhuma transação encontrada para os filtros" | `spec/requests/transactions_spec.rb:416-419`: `get transactions_path(from: "10/09/2026")` on a user with no transactions, then `assert_select "[data-component=empty-state] *", text: /Nenhuma transação encontrada para os filtros/` | Exact message from the assumption row. The plain message "Nenhuma transação encontrada" does not match the regex, so the test tells the two apart | N2 killed |
| "Limpar filtros" removes `month`, the filters and `per_page`, and keeps only `uncategorized=1` | `spec/requests/transactions_spec.rb:408-413`: `get transactions_path(month: "2026-09", per_page: 50, description: "uber")`, then `assert_select "form a[href=?]", transactions_path, text: "Limpar filtros"` (an exact href of `/transactions`); the `uncategorized` half is at :405 | Exact href, so any kept param fails the test | N1 killed |

**Status**: ✅ All 33 spec items have `file:line` evidence that matches the spec outcome. SP-3 and SP-4 are resolved by the new assumptions. SP-1 and SP-2 remain non-blocking precision gaps on static assets.

### Spec-precision gaps (non-blocking, carried over)

- **SP-1** ICON AC 1: the rounded corners (`rx`) and the "$" glyph shape are not asserted. Low risk because the SVG is a static file.
- **SP-2** ICON AC 3: "do mesmo desenho" cannot be checked by a test as written. Only the format and size are checked.

---

## Discrimination Sensor

**Isolation**: a temporary `git worktree add --detach <scratchpad>/wt HEAD` (0a3a179), outside the repo. Each run used `docker compose run --rm -T -v <scratchpad>/wt:/app -e RAILS_ENV=test web ...`, which overrides the `.:/app` bind mount. Inside the container each mutation backed up `app/`, applied a `sed` edit, echoed the mutated line to prove it was applied, ran the 6 in-scope spec files, then restored `app/`. The unmutated scratch baseline was 151 examples, 0 failures. `git status --porcelain` of the real tree was captured before the sensor and matched it exactly afterwards. The worktree was removed with `--force` and pruned, and `git worktree list` shows only the main tree.

| # | File:line | Mutation | Killed? |
| - | --------- | -------- | ------- |
| M24 (re-run) | `app/views/transactions/index.html.erb:63` | `paginate @transactions, params: { category_id: nil, from: nil, to: nil, uncategorized: nil, month: nil }` | ✅ Killed (`spec/requests/transactions_spec.rb:267`, `spec/requests/transactions_spec.rb:280`) |
| M24a (new) | `app/views/transactions/index.html.erb:63` | drop only `month` from the links | ✅ Killed (`spec/requests/transactions_spec.rb:267`) |
| M24b (new) | `app/views/transactions/index.html.erb:63` | drop only `uncategorized` from the links | ✅ Killed (`spec/requests/transactions_spec.rb:280`) |
| M1 (regression) | `app/models/transaction.rb:17` | drop `unaccent(...)` on both sides | ✅ Killed (`spec/requests/transactions_spec.rb:97`, `spec/models/transaction_spec.rb:156`) |
| M4 (regression) | `app/models/category.rb:37` | `self_and_subcategory_ids = [ id ]` | ✅ Killed (`spec/requests/transactions_spec.rb:127`, `spec/models/transaction_spec.rb:198`, `spec/models/category_spec.rb:187`) |
| M8 (regression) | `app/controllers/transactions_controller.rb:49` | accept any positive `per_page` | ✅ Killed (`spec/requests/transactions_spec.rb:248`, `spec/requests/transactions_spec.rb:359`) |
| N1 (new assumption) | `app/views/transactions/index.html.erb:14` | "Limpar filtros" keeps `month` | ✅ Killed (`spec/requests/transactions_spec.rb:408`) |
| N2 (new assumption) | `app/views/transactions/index.html.erb:15` | an invalid `from`/`to` does not count as an active filter (`Transaction.date_from_param`) | ✅ Killed (`spec/requests/transactions_spec.rb:416`) |

The other 20 mutants from iteration 1 (M2, M3, M5-M7, M9-M23) were not re-run. Commit 0a3a179 only adds test examples and spec rows, and the app code is byte-identical to b241930 (`git show --stat HEAD` lists only `spec/requests/transactions_spec.rb` and `spec.md`). M6, M7 and M16 stay classified as equivalent mutants (reasoning in iteration 1: the base relation is user-scoped, and `description` is `null: false`).

**Sensor depth**: expanded (8 mutations this pass; 24 + 4 new across both passes)
**Sensor outcome**: 8 of 8 killed, 0 survived. No surviving mutant that a user could observe.

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ |
| Surgical changes | ✅ (the fix commit touches only the spec file and spec.md) |
| No scope creep | ✅ |
| Matches patterns | ✅ |
| Spec-anchored outcome check (asserted values match spec) | ✅ (PAGE AC 4 now compares the whole query with `eq`) |
| Per-layer Coverage Expectation met | ✅ |
| Every test maps to a spec requirement | ✅ (the 4 new examples map to PAGE AC 4 and to the two new Assumptions rows) |
| Documented guidelines followed: `~/.claude/rules/principles.md`, `rails-dev` + memory exceptions (RSpec + FactoryBot) | ✅ |

Notes (non-blocking):
- `spec/requests/transactions_spec.rb:257-265` (the older `href*=` example) is now redundant with :267, but it is harmless.
- `per_page=10abc` is read as 10 (`to_s.to_i`). The spec does not cover this value.

---

## Gate Check

- **rspec**: `docker compose run --rm -T -e RAILS_ENV=test web bundle exec rspec` gave 542 examples, 0 failures, exit 0. That matches the expected 542 (538 + 4 new examples; none removed or skipped).
- **rubocop**: `docker compose run --rm -T web bundle exec rubocop` inspected 144 files with no offenses, exit 0.
- **brakeman**: `docker compose run --rm -T web bundle exec brakeman --no-pager -q` gave Errors: 0, Security Warnings: 0, exit 0.
- **Environment note**: `bin/brakeman --no-pager -q` (the literal Build gate command in tasks.md) exits 5 only with "Brakeman 8.0.6 is not the latest version 8.1.0", because the wrapper adds `--ensure-latest`. The cause is an upstream gem release, not this feature. Fix it with `bundle update brakeman` if the user wants that.
- **Test count**: 481 before the feature, 542 after (+61).
- **Skipped tests**: none.

---

## Fix Plans

None required for the feature.

Optional, environment: bump brakeman (`bundle update brakeman`) so the `bin/brakeman` gate wrapper exits 0 again. This is a user decision and outside the feature scope.

---

## Requirement Traceability Update

| Requirement | Previous Status | New Status |
| ----------- | --------------- | ---------- |
| FILT-01 | Implementing | ✅ Verified |
| FILT-02 | Implementing | ✅ Verified |
| FILT-03 | Implementing | ✅ Verified |
| FILT-04 | Implementing | ✅ Verified |
| FILT-05 | Implementing | ✅ Verified |
| FILT-06 | Implementing | ✅ Verified |
| FILT-07 | Implementing | ✅ Verified |
| PAGE-01 | Implementing | ✅ Verified |
| PAGE-02 | Needs Fix | ✅ Verified |
| IMPF-01 | Implementing | ✅ Verified |
| ICON-01 | Implementing | ✅ Verified (precision gaps SP-1, SP-2) |
| ICON-02 | Implementing | ✅ Verified |

(The Verifier did not edit spec.md; the orchestrator applies these statuses.)

---

## Summary

**Overall**: ✅ Ready

**Spec-anchored check**: 33 of 33 items matched the spec outcome. 2 non-blocking precision gaps remain (SP-1, SP-2, both static icon assets). SP-3 and SP-4 are resolved by the assumptions and tests.
**Sensor**: 8 injected, 8 killed, 0 survived
**Gate**: 542 passed, 0 failed; rubocop clean; brakeman 0 warnings (environment note on `bin/brakeman --ensure-latest`)

**What works**: all filters and their combination; pagination links that keep every filter, `month`, `uncategorized` and `per_page`; two-user isolation; inclusive dates; unaccent and literal `%`/`_`; per-page choice and fallback; form state; empty states, including the invalid-date case; the "Limpar filtros" target; the import notice; the icon assets and favicon link.

**Issues found**: none blocking.

**Next steps**: the orchestrator marks the requirements Verified. The brakeman bump is optional.
