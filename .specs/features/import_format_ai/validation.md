# Validation Report: import_format_ai - PASS ✅

**Date**: 2026-11-15
**Spec**: `.specs/features/import_format_ai/spec.md` (IFA-01..IFA-38)
**Diff range**: `master..feat/import-format-ai` (merge-base `f10fbcc`, commits `1efe96a..75856a1`, 6 commits)
**Verifier**: independent sub-agent (author ≠ verifier)
**Rounds**: round 1 at `88a319c` failed (31/35 mutants killed; gaps in IFA-19, IFA-24 and IFA-29). Round 2 at `75856a1` passes. Fix commit `75856a1` is test-only (`spec/services/import_formats/generation_spec.rb`) plus a spec Assumptions edit; it has no `app/`, `config/` or `db/` changes.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1 | ✅ Done | `spec/initializers/ruby_llm_spec.rb:16,23` |
| T2 | ✅ Done | Migration backfill has no committed test (matrix: migration = build gate only); Verifier checked it by hand, see IFA-11 |
| T3 | ✅ Done | Request specs + Playwright `e2e/playwright/e2e/imports.spec.ts:22` |
| T4 | ✅ Done | Round-1 survivors closed by `75856a1` |
| T5 | ✅ Done | All Process mutants killed |

---

## Spec-Anchored Acceptance Criteria

All line references are at `75856a1`.

| AC | Spec-defined outcome | `file:line` + assertion | Covered? |
| -- | -------------------- | ----------------------- | ------ |
| IFA-01 | No model: no "Nova conta com IA", no "Nome da conta" | `spec/requests/imports_spec.rb:304`: `assert_select "option", text: "Nova conta com IA", count: 0` and `input[name=import[new_account_name]]` count 0; `e2e/playwright/e2e/imports.spec.ts:22`: `getByText("Nova conta com IA")).toHaveCount(0)` | ✅ |
| IFA-02 | 422, no Import, field error "Importação com IA indisponível: nenhum modelo configurado" | `spec/requests/imports_spec.rb:350`: `have_http_status(:unprocessable_content)`, `Import.count == 0`, `assert_select "#new_account_name_error", text: "Importação com IA indisponível: nenhum modelo configurado"`; `spec/models/import_spec.rb:191` | ✅ |
| IFA-03 | "Origem" select with "Conta existente"/"Nova conta com IA"; AI option shows "Nome da conta" | `spec/requests/imports_spec.rb:315`: `options.map{[text,value]} == [["Conta existente","existing"],["Nova conta com IA","ai"]]`, `[data-visibility-show-value=ai] input[name=import[new_account_name]]` | ✅ (the client-side toggle is checked through the markup; the reused `visibility_controller.js` is not browser-tested with a model, and spec Out of Scope excludes AI E2E) |
| IFA-04 | Model + no accounts: only AI fields, no empty state | `spec/requests/imports_spec.rb:333`: `[data-component=empty-state]` count 0, `select[name=import[account_id]]` count 0, `input[name=import[new_account_name]]` | ✅ |
| IFA-05 | 422, no Import, "não pode ficar em branco" ("" and spaces) | `spec/requests/imports_spec.rb:375`: `["", "   "]` → 422, `Import.count == 0`, `#new_account_name_error` text "não pode ficar em branco"; `spec/models/import_spec.rb:153` | ✅ |
| IFA-06 | Case/space-insensitive Account or ImportFormat match → 422, no Import, no job, "Nome já em uso" | `spec/requests/imports_spec.rb:388`: `not_to have_enqueued_job(ImportJob)`, 422, `#new_account_name_error` "Nome já em uso"; `spec/models/import_spec.rb:170,182` | ✅ |
| IFA-07 | `pending`, session `user_id`, nil `account_id`, stripped name, job, 302 to `/imports/:id` | `spec/requests/imports_spec.rb:359`: `[user, account, status, new_account_name] == [owner, nil, "pending", "Banco Inter"]`, `have_been_enqueued.with(import)`, `have_http_status(:found)`, `redirect_to(import_path(import))` | ✅ |
| IFA-08 | 422 "Envie um arquivo .csv ou .pdf" / "Arquivo maior que 5 MB" | `spec/requests/imports_spec.rb:401`: `assert_select "#file_error", text: message` | ✅ |
| IFA-09 | Own account → Import with account + session user, 302 | `spec/requests/imports_spec.rb:413`: `[user, account, new_account_name] == [user, account, nil]`, `redirect_to(import_path(import))` | ✅ |
| IFA-10 | Other user's account → 404, no Import | `spec/requests/imports_spec.rb:423`, `:286`: `have_http_status(:not_found)`, `Import.count == 0` | ✅ |
| IFA-11 | `user_id` NOT NULL + FK; backfill from the account | `spec/models/import_spec.rb:143`: `update_column(:user_id, nil)` raises `NotNullViolation`; `:129`. Backfill/FK: the Verifier ran the migration on a scratch DB (`fc_verify_scratch`, since dropped): `[[1,1,1],[2,1,1],[3,2,2]]` (import.user_id = account.user_id), `user_id null=false`, FK `user_id → users` | ✅ (backfill shown by the Verifier's run, not by a test; accepted per matrix) |
| IFA-12 | Own imports with/without account, none of other user; "Conta" = account name or `new_account_name` | `spec/requests/imports_spec.rb:433`: `rows == [["Banco Inter", …, "Falhou"], ["Nubank", …, "Pendente"]]`; `spec/models/user_spec.rb:59` | ✅ |
| IFA-13 | 200 with status | `spec/requests/imports_spec.rb:447`: `have_http_status(:ok)`, `[data-import-status=processing]` | ✅ |
| IFA-14 | "Gerando formato com IA" vs "Processando" | `spec/models/import_spec.rb:224`: `eq("Gerando formato com IA")` / `eq("Processando")`; `spec/requests/imports_spec.rb:447` | ✅ |
| IFA-15 | Other user's import GET/DELETE → 404, nothing deleted | `spec/requests/imports_spec.rb:468` (no account), `:85`, `:205` (with account): 404 + `not_to change(Import, :count)` | ✅ |
| IFA-16 | DELETE own failed no-account → 303 `/imports`, "Importação apagada" | `spec/requests/imports_spec.rb:457`: `Import.exists? == false`, `have_http_status(:see_other)`, `flash[:notice] == "Importação apagada"` | ✅ |
| IFA-17 | Structured output with only the file_type vocabulary; enums restricted | `spec/services/import_formats/generation_spec.rb:92`: CSV `properties.keys`/`required` match_array, `amount_format == {type: "string", enum: %w[decimal_point decimal_comma]}`, `sign` enum; `:106` PDF keys | ✅ |
| IFA-18 | `file_type` from extension, `name` from `new_account_name` | `spec/services/import_formats/generation_spec.rb:82`: `have_attributes(file_type: "csv", name: "Banco Inter", user_id: user.id)` | ✅ |
| IFA-19 | PdfText / raw CSV text, cut at exactly 30 KB without breaking UTF-8 | `spec/services/import_formats/generation_spec.rb:117`; `:128`: `cut = csv.byteslice(0, 30.kilobytes).scrub("")`, `cut.bytesize == 30.kilobytes - 1`, `expect(sent).to end_with("\n\n#{cut}")`, `be_valid_encoding`, `rows.size == 1001` | ✅ (round 1 gap closed: G10, G11, G18, G19, G20 killed) |
| IFA-20 | Configured model; provider + `assume_model_exists: true` when set | `spec/services/import_formats/generation_spec.rb:168`: `have_received(:chat).with(model: "modelo-de-teste", provider: nil, assume_model_exists: false)` / `(provider: :ollama, assume_model_exists: true)`; `spec/initializers/ruby_llm_spec.rb:16,23` | ✅ |
| IFA-21 | Hints per field + same-file_type defaults as examples | `spec/services/import_formats/generation_spec.rb:155`: includes hint lines, `"Cartão XP: …to_json"`, `"Cartão Nubank: …to_json"`, not `"Conta Nubank:"` | ✅ (samples 2 of 10 hints) |
| IFA-22 | Valid format reading the file, ≥1 row, PDF total matches → accepted unsaved + result | `spec/services/import_formats/generation_spec.rb:65` (x3 fixtures): `be_new_record`, `rows == expected.rows`, totals equal, `ImportFormat.count == 0` | ✅ |
| IFA-23 | Not a JSON object → "Resposta do modelo fora do formato esperado" | `spec/services/import_formats/generation_spec.rb:197`: `"não sei"`, `"[1, 2]"` → `eq("Resposta do modelo fora do formato esperado")` | ✅ |
| IFA-24 | full_messages joined by "; ", excluding name | `spec/services/import_formats/generation_spec.rb:202`: `eq("Formato do valor não está incluído na lista; Sinal não está incluído na lista")`; `:208`; `:216`: taken by an `ImportFormat` created after the import → `generated.import_format.name == "Banco Já Existe"` | ✅ (round 1 gap closed: G5 killed) |
| IFA-25 | UnrecognizedFile / UnreadableLine / Regexp::TimeoutError → `Importers::FailureMessage` | `spec/services/import_formats/generation_spec.rb:226`: `eq("Arquivo não reconhecido como Banco Novo")`; `:232` `start_with("Linha 2 não pôde ser lida: ")`; `:238` `eq("Padrão do formato demorou demais para ler o arquivo")` | ✅ |
| IFA-26 | PDF without/unmatched total pattern → "O formato precisa do padrão de total da fatura" | `spec/services/import_formats/generation_spec.rb:246`: both cases `eq(...)` | ✅ |
| IFA-27 | "Total lido R$ X difere do impresso R$ Y" pt-BR | `spec/services/import_formats/generation_spec.rb:254`: `eq("Total lido R$ 370,15 difere do impresso R$ 367,56")` | ✅ |
| IFA-28 | No rows → "Nenhuma transação encontrada no arquivo" | `spec/services/import_formats/generation_spec.rb:260`: `raise_error(Failed, "Nenhuma transação encontrada no arquivo")` | ✅ |
| IFA-29 | Retry in the same conversation, sending the failure | `spec/services/import_formats/generation_spec.rb:267`: `messages.size == 2`, `messages.second` includes failure; `:145`: default chat, `have_received(:chat).once`, `chat.messages.size == 2` | ✅ (round 1 gap closed: G17 killed) |
| IFA-30 | Stop after 3 calls with the last failure message | `spec/services/import_formats/generation_spec.rb:278`: `eq("Arquivo não reconhecido como Banco Novo")`, `messages.size == 3` | ✅ |
| IFA-31 | Provider config/401/403/payment/context error → no retry, "Não foi possível usar o modelo <modelo>: <msg>" | `spec/services/import_formats/generation_spec.rb:301` (x6, including `ModelNotFoundError`, now listed in the spec Assumptions): `raise_error(Failed, "Não foi possível usar o modelo modelo-de-teste: #{error.message}")`, `messages.size == 1`; `:310` ServerError not caught | ✅ |
| IFA-32 | Event with model, attempt, `result`, error, `usage{input,output}` | `spec/services/import_formats/generation_spec.rb:320`: full payload `eq([...])`; `:331` provider_error with nil usage; `:342` nil tokens | ✅ (key names per logged SPEC_DEVIATION) |
| IFA-33 | With account → current path, no model call | `spec/services/imports/process_spec.rb:423` | ✅ |
| IFA-34 | One transaction: format + account + link + `statement_due_on` + rows with rules; `completed` with counts | `spec/services/imports/process_spec.rb:322`: `[status, account_id, statement_due_on] == ["completed", account.id, Date.new(2026, 9, 9)]`, counts `[8, 0]`, rule category; `:343` `[3, 1]` | ✅ |
| IFA-35 | Generation fails → `failed` with message, nothing created, nil account/due date | `spec/services/imports/process_spec.rb:352`: `[status, error_message] == ["failed", "Total lido …"]`, `expect_nothing_created` | ✅ |
| IFA-36 | Name taken after upload → rollback, "Nome já em uso" | `spec/services/imports/process_spec.rb:362` (Account), `:376` (ImportFormat), `:389` (unique index) | ✅ |
| IFA-37 | Unexpected error while saving → rollback, "Erro inesperado ao processar o arquivo" | `spec/services/imports/process_spec.rb:401`, `:413` | ✅ |
| IFA-38 | Broadcast at start and end via `imports/_import` | `spec/services/imports/process_spec.rb:432`: 2 `replace` to `import_#{id}`, first includes "Gerando formato com IA", last `data-import-status="completed"` | ✅ |

**Status**: ✅ 38/38 ACs covered with spec-anchored assertions; 0 spec-precision gaps.

### Spec-precision notes

- IFA-31: `ModelNotFoundError` is now in the provider-errors Assumptions row (`75856a1`), so spec and code agree.
- IFA-25 UnreadableLine: the test checks the prefix only (`start_with`), which is enough because that message has no format name.
- IFA-32: `usage: { input:, output: }` matches the spec text and the SPEC_DEVIATION row.

---

## Discrimination Sensor

Scratch: `git worktree add --detach` at the commit under test, mounted with `docker compose run --rm -v <wt>:/app web`. A driver applied each mutation, ran the specs, then restored the file. Both worktrees were removed afterwards.

### Round 1 (`88a319c`): 31/35 killed

| # | File:line | Mutation | Killed? | Killing test |
| - | --------- | -------- | ------- | ------------ |
| G1 | `app/services/import_formats/generation.rb:46` | `attempt == MAX_ATTEMPTS` → `>` | ✅ | `generation_spec.rb` failed-attempt examples (10) |
| G2 | `generation.rb:99` | PDF missing-total check → `false` | ✅ | IFA-26 example |
| G3 | `generation.rb:101` | mismatch check → `false` | ✅ | IFA-27 example |
| G4 | `generation.rb:97` | empty-rows check → `false` | ✅ | IFA-28 example |
| G5 | `generation.rb:85` | name errors no longer excluded | ❌ Survived | - |
| G6 | `generation.rb:15` | drop `ContextLengthExceededError` | ✅ | IFA-31 example |
| G7 | `generation.rb:58` | `provider_error` → `rejected` | ✅ | IFA-32 provider_error example |
| G8 | `generation.rb:112` | swap usage input/output | ✅ | IFA-32 payload example |
| G9 | `generation.rb:8` | `30.kilobytes` → `32.kilobytes` | ✅ | 30 KB example |
| G10 | `generation.rb:165` | cut `+ 64` bytes | ❌ Survived | - |
| G11 | `generation.rb:165` | cut `- 64` bytes | ❌ Survived | - |
| G12 | `generation.rb:93` | wrong `format_name:` | ✅ | IFA-25, IFA-30 examples |
| G13 | `generation.rb:171` | retry message drops failure text | ✅ | IFA-29, IFA-30 examples |
| G14 | `generation.rb:63` | drop `name:` from merge | ✅ | IFA-22 (x3), IFA-18 examples |
| G15 | `generation.rb:122` | `assume_model_exists: true` always | ✅ | IFA-20 example |
| G16 | `generation.rb:45` | rejected event without tokens | ✅ | IFA-32 payload example |
| G17 | `generation.rb:116` | new chat per attempt (no memo) | ❌ Survived | - |
| P1 | `app/services/imports/process.rb:53` | no transaction | ✅ | `process_spec.rb:362,401` |
| P2 | `process.rb:60` | name-taken branch → `if false` | ✅ | `process_spec.rb:362,376` |
| P3 | `process.rb:66` | `RecordNotUnique` → unexpected msg | ✅ | `process_spec.rb:389` |
| P4 | `process.rb:56` | drop `statement_due_on` | ✅ | `process_spec.rb:322` |
| P5 | `process.rb:49` | drop `reload` | ✅ | `process_spec.rb:401` |
| P6 | `process.rb:16` | always take the account path | ✅ | `process_spec.rb:322,343,352…` |
| P7 | `process.rb:46` | Failed → unexpected msg | ✅ | `process_spec.rb:352` |
| M1 | `app/models/import.rb:91` | case-sensitive name check | ✅ | `import_spec.rb:170`, `imports_spec.rb:388` |
| M2 | `import.rb:80` | drop import_formats name check | ✅ | `import_spec.rb:170`, `imports_spec.rb:388` |
| M3 | `import.rb:24` | `generation_available` never runs | ✅ | `import_spec.rb:191`, `imports_spec.rb:350` |
| M4 | `import.rb:17` | drop `normalizes` strip | ✅ | `import_spec.rb:162,170`, `imports_spec.rb:359,388` |
| M5 | `import.rb:31` | status_label ignores account | ✅ | `import_spec.rb:224`, `imports_spec.rb:178` |
| M6 | `import.rb:23` | name check also on update | ✅ | `import_spec.rb:198`, `process_spec.rb:362,376` |
| C1 | `app/controllers/imports_controller.rb:44` | `@new_account_offered = true` | ✅ | `imports_spec.rb:97,304` |
| C2 | `imports_controller.rb:44` | drop the `!new_account_name.nil?` fallback | ✅ | `imports_spec.rb:350` |
| C3 | `imports_controller.rb:51` | unscoped `Account.find` | ✅ | `imports_spec.rb:286,423` |
| C4 | `imports_controller.rb:39` | unscoped `Import.find` | ✅ | `imports_spec.rb:85,205,468` |
| V1 | `app/views/imports/index.html.erb:14` | `account&.name` | ✅ | `imports_spec.rb:433` |

### Round 2 (`75856a1`): 14/14 killed

Baseline before mutating: `generation_spec.rb` 35 examples, 0 failures.

| # | File:line | Mutation | Killed? | Killing test |
| - | --------- | -------- | ------- | ------------ |
| G5 | `generation.rb:85` | `reject { false }` | ✅ | `spec/services/import_formats/generation_spec.rb:216` |
| G10 | `generation.rb:165` | `byteslice(0, MAX_TEXT_BYTES + 64)` | ✅ | `generation_spec.rb:128` |
| G11 | `generation.rb:165` | `byteslice(0, MAX_TEXT_BYTES - 64)` | ✅ | `generation_spec.rb:128` |
| G17 | `generation.rb:116` | drop `@configured_chat ||=` | ✅ | `generation_spec.rb:145` |
| G18 (new) | `generation.rb:165` | drop `.scrub("")` | ✅ | `generation_spec.rb:128` |
| G19 (new) | `generation.rb:165` | `.scrub` (replacement char) | ✅ | `generation_spec.rb:128` |
| G20 (new) | `generation.rb:165` | `byteslice(0, MAX_TEXT_BYTES + 1)` | ✅ | `generation_spec.rb:128` |
| G1 (spot) | `generation.rb:46` | `attempt > MAX_ATTEMPTS` | ✅ | `generation_spec.rb:197,202,208…` (10) |
| G3 (spot) | `generation.rb:101` | mismatch → `false` | ✅ | `generation_spec.rb:254` |
| G8 (spot) | `generation.rb:112` | swap usage | ✅ | `generation_spec.rb:320` |
| G13 (spot) | `generation.rb:171` | retry drops failure | ✅ | `generation_spec.rb:267,278` |
| P1 (spot) | `process.rb:53` | no transaction | ✅ | `spec/services/imports/process_spec.rb:362,401` |
| M1 (spot) | `import.rb:91` | case-sensitive name | ✅ | `spec/models/import_spec.rb:170`, `spec/requests/imports_spec.rb:388` |
| C4 (spot) | `imports_controller.rb:39` | unscoped `Import.find` | ✅ | `spec/requests/imports_spec.rb:85,205,468` |

**Sensor depth**: expanded (core domain), 35 mutants in round 1 + 14 in round 2 (3 of them new)
**Result**: round 2 killed all 14 mutants, including every round-1 survivor - PASS ✅

**Isolation**: real-tree porcelain before round 2 was `?? .design/formato-com-ia.md`, `?? .specs/features/import_format_ai/validation.md`. It is identical after `git worktree remove --force` + `git worktree prune`.

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ |
| Surgical changes | ✅ (note: `cab9d77` also carries a `lessons.py` 45-day auto-prune of 23 stale candidates. That is legitimate script bookkeeping, unrelated to the commit's subject) |
| No scope creep | ✅ |
| Matches patterns | ✅ collaborators injected by constructor (`chat:`, `generation:`); no side-effect callbacks |
| Spec-anchored outcome check | ✅ |
| Per-layer Coverage Expectation met | ✅ |
| Every test maps to a spec requirement | ✅ |
| Documented guidelines followed: `~/.claude/rules/principles.md`, `tasks.md` matrix, STATE AD-009/AD-014/AD-016 | ✅ |

---

## Edge Cases

- [x] Deleting a no-account Import does not touch accounts (`spec/requests/imports_spec.rb:457`)
- [x] File over 30 KB: exactly the first 30 KB is sent (a split character is dropped) and the whole file is read (`spec/services/import_formats/generation_spec.rb:128`, `rows.size == 1001`)

---

## Gate Check

- **Gate command**: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"` (against the scratch worktree at `75856a1`)
- **Rubocop**: 189 files, no offenses. **Brakeman**: 0 errors, 0 warnings
- **Tests**: 791 passed, 0 failed, 0 skipped
- **Test count before feature** (master `f10fbcc`): 714
- **Test count after feature**: 791 (round 1: 790; +1 example from the fix round)
- **Delta**: +77, none removed
- **Notes**: 1 RSpec deprecation (implicit block expectation with `Import::InvalidTransition`), already present before this feature

---

## Fix Plans

None open. The round-1 fixes (G5, G10/G11, G17, and the `ModelNotFoundError` spec row) landed in `75856a1` and are verified above.

---

## Requirement Traceability Update

| Requirement | Previous Status | New Status |
| ----------- | --------------- | ---------- |
| IFA-01..IFA-38 | Implementing | ✅ Verified |

---

## Summary

**Overall**: ✅ Ready

**Spec-anchored check**: 38/38 ACs match the spec outcome; 0 spec-precision gaps
**Sensor**: round 2 killed 14/14 (round 1: 31/35; all 4 survivors now killed)
**Gate**: 791 passed, 0 failed

**What works**: the Import model, controller and views; Generation (acceptance checks, retry bound in one conversation, provider errors, event payload, exact 30 KB UTF-8-safe cut); Process (transaction, rollback, name taken, unexpected errors, broadcasts).

**Next steps**: none. The feature is done. Lessons L-056..L-059 were recorded in round 1; round 2 found no new signal.
