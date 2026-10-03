# Categorization Modal Validation

## Validation: categorization_modal - PASS

**Verdict**: PASS
**Date**: 2026-10-02
**Round**: rodada 2 de 3 (a rodada 1 deu FAIL por causa do M14)
**Spec**: `.specs/features/categorization_modal/spec.md`
**Diff range**: `758cc8f..35eb0fd` (HEAD `35eb0fd`; commits `c557c79`, `dd831ab`, `6e27785`, `be381e3`, `008a0de`, `00a8e97`, `79096c2`, `35eb0fd`). A mudança em `db/seeds.rb`, não commitada, fica fora do escopo.
**Verifier**: sub-agente independente (autor ≠ verificador), evidence-or-zero

O fix `35eb0fd` fecha o gap da rodada 1. `spec/requests/transactions_spec.rb:738` agora tem `expect(response).to have_http_status(:see_other)`, e o M14 rodado de novo num worktree isolado morre em `:731`. O N+1 da coluna Categoria também foi resolvido: `app/controllers/transactions_controller.rb:10` passou a usar `includes(:account, :category)`. Quatro mutações novas morreram (M19 a M22). No total, 22 de 22 mutações foram mortas. O gate está verde: 566 exemplos, 0 falhas, RuboCop sem ofensas, Brakeman com 0 warnings.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1 | ✅ Done | `c557c79`; `spec/system/category_subcategory_spec.rb` |
| T2 | ✅ Done | `dd831ab`; `spec/requests/transactions_spec.rb:55-123`, `:403-485` |
| T3 | ✅ Done | `6e27785`; service + job specs |
| T4 | ✅ Done | `be381e3`; `spec/services/category_assignment_spec.rb` |
| T5 | ✅ Done | `008a0de`; o assert de 303 sem Turbo veio no T8 |
| T6 | ✅ Done | `00a8e97`; `spec/system/categorize_modal_spec.rb` |
| T7 | ✅ Done | `79096c2`; `spec/requests/category_rules_spec.rb:15-21` |
| T8 | ✅ Done | `35eb0fd`; `spec/requests/transactions_spec.rb:738` (`have_http_status(:see_other)`), `app/controllers/transactions_controller.rb:10` (`includes(:account, :category)`) |

---

## Spec-Anchored Acceptance Criteria

### P1: Salvar subcategoria

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| 1 | escolher a mãe esconde **e** desabilita "Tipo" | `spec/system/category_subcategory_spec.rb:13` - `expect(page).to have_no_field("Tipo", visible: :visible)`; desabilitar é provado de forma indireta pelo envio em `:14-19` (o `kind` é `required`; sem `disabled` a validação nativa bloqueia o envio; o M1 morre aqui) | ✅ PASS (o disabled não tem assert direto, mas o M1 prova que o teste discrimina) |
| 2 | cria a subcategoria com o tipo da mãe | `spec/system/category_subcategory_spec.rb:16-19` - `have_current_path(categories_path)`, `subcategory.parent eq(parent)`, `subcategory.kind eq("expense")` | ✅ PASS (nota: a factory também usa `expense` como padrão, mas `kind` é `null: false` sem default no banco, então o valor vem da herança) |
| 3 | mãe em branco mostra e habilita "Tipo" | `spec/system/category_subcategory_spec.rb:32` - `have_field("Tipo", visible: :visible, disabled: false)` | ✅ PASS |

### P1: Filtrar por "Sem categoria"

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| 1 | sem botões "Todas"/"Sem categoria" acima do filtro | `spec/requests/transactions_spec.rb:73-74` - `assert_select "a", text: "Todas", count: 0` / `"Sem categoria", count: 0` | ✅ PASS |
| 2 | opções na ordem "Todas", "Sem categoria", categorias | `spec/requests/transactions_spec.rb:415` - `eq([ "Todas", "Sem categoria", "Alimentação", "— Mercado", "Outra" ])` | ✅ PASS |
| 3 | `category_id=none` lista só as sem categoria, com o título "Sem categoria" | `spec/requests/transactions_spec.rb:64-65` - `eq([ "SEM CATEGORIA" ])`, `assert_select "h1", text: "Sem categoria"` | ✅ PASS |
| 4 | `uncategorized=1` lista só as sem categoria e marca a opção | `spec/requests/transactions_spec.rb:83-84` - `option[selected][value=?]", "none"`, `eq([ "SEM CATEGORIA" ])` | ✅ PASS |
| 5 | a paginação preserva `category_id=none`, `per_page` e os filtros | `spec/requests/transactions_spec.rb:105` - `parse_nested_query(...) eq(filters.merge("page" => "2"))` | ✅ PASS (com `description` como "demais filtros"; o filtro combinado está em `:95`) |
| 6 | "Limpar filtros" abre `/transactions` sem filtros | `spec/requests/transactions_spec.rb:476` (com `none` + description) e `:484` - `assert_select "form a[href=?]", transactions_path, text: "Limpar filtros"` | ✅ PASS (o href exato é `/transactions`; o clique não é exercitado) |
| 7 | vazio: "Nenhuma transação encontrada para os filtros" com outro filtro, "Tudo categorizado" sem | `spec/requests/transactions_spec.rb:113` - `text: /Tudo categorizado/`; `:121` - `text: /Nenhuma transação encontrada para os filtros/` | ✅ PASS |

### P1: Categorizar por modal

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| 1 | botão "Categorizar" por linha, sem select inline | `spec/requests/transactions_spec.rb:559-563` - botão com `data-url`, `data-description`, `data-category-id`; `css_select("tbody select") be_empty` | ✅ PASS |
| 2 | o modal tem "Categoria", "Padrão" preenchido com a descrição, dois checkboxes e "Salvar" | `spec/requests/transactions_spec.rb:571-584` (labels, campos, submit `Salvar`); `spec/system/categorize_modal_spec.rb:26-28` - `have_field("Padrão", with: "UBER TRIP 01")`, `have_unchecked_field(...)` x2 | ✅ PASS |
| 3 | categoriza com `category_source: manual` | `spec/requests/transactions_spec.rb:652` - `eq("category_id" => groceries.id, "category_source" => "manual")`; `spec/services/category_assignment_spec.rb:23` | ✅ PASS |
| 4 | "Criar regra" cria `CategoryRule` do usuário com o padrão e a categoria | `spec/requests/transactions_spec.rb:694` - `change { user.category_rules.where(pattern: "UBER", category: groceries).count }.by(1)`; `spec/services/category_assignment_spec.rb:31` | ✅ PASS |
| 5 | desmarcado não cria regra | `spec/requests/transactions_spec.rb:686`, `:700` - `not_change(CategoryRule, :count)`; `spec/services/category_assignment_spec.rb:21`, `:38` | ✅ PASS |
| 6 | "Aplicar" enfileira o job; o job categoriza, com `rule`, as sem categoria do usuário cujo texto contém o padrão (ignorando caixa) | `spec/requests/transactions_spec.rb:700` - `have_enqueued_job(ApplyCategoryToMatchingJob).with(user, "UBER", groceries)`; `spec/services/categories/apply_to_matching_spec.rb:24-26` - `have_attributes(category_id: category.id, category_source: "rule")` com "Uber" vs "UBER TRIP"/"pagamento uber eats"; `spec/jobs/apply_category_to_matching_job_spec.rb:14` | ✅ PASS |
| 7 | desmarcado não enfileira | `spec/requests/transactions_spec.rb:686`, `:695` - `not_have_enqueued_job`; `spec/services/category_assignment_spec.rb:21`, `:29` | ✅ PASS |
| 8 | o job não toca categorizadas nem transações de outro usuário | `spec/services/categories/apply_to_matching_spec.rb:35` - `have_attributes(category_id: other.id, category_source: "manual")`; `:45` - `foreign.reload.category_id be_nil` | ✅ PASS (o M2 e o M3 morrem) |
| 9 | regra duplicada: Turbo 422 + "Padrão já está em uso", sem categorizar e sem job; sem Turbo, **303** + `alert` | Turbo: `spec/requests/transactions_spec.rb:715-719` - `not_have_enqueued_job`, `have_http_status(:unprocessable_content)`, `eq("Padrão já está em uso")`, `category_id be_nil`; sem Turbo: `:738-740` - `have_http_status(:see_other)`, `redirect_to(transactions_path(uncategorized: 1))`, `flash[:alert] eq("Padrão já está em uso")` | ✅ PASS (rodada 2: o M14 agora morre em `:731`) |
| 10 | padrão em branco com algum checkbox: 422 + "Padrão não pode ficar em branco", sem categorizar e sem job | `spec/requests/transactions_spec.rb:724-728`; `spec/services/category_assignment_spec.rb:58-67` (3 combinações) - `eq([ "Padrão não pode ficar em branco" ])` | ✅ PASS |
| 11 | na fila, remove a linha e fecha o modal | `spec/requests/transactions_spec.rb:670` - `stream("remove", "transaction_#{id}") be_present`; `spec/system/categorize_modal_spec.rb:36-37` - `have_no_css("dialog[open]")`, `have_no_css("tr", text: "UBER TRIP 01")` | ✅ PASS |
| 12 | fora da fila, atualiza a linha com a nova categoria e fecha o modal | `spec/requests/transactions_spec.rb:749-754` - stream `replace`, `td:last-child` inclui "Mercado", `button[data-category-id=groceries]`, sem `remove`; `spec/system/categorize_modal_spec.rb:76-77` - modal fechado, `tr` com `/UBER TRIP 01.*Lazer/m` | ✅ PASS |
| 13 | com "Aplicar", mostra o aviso exato | `spec/requests/transactions_spec.rb:703` - `eq("Transação categorizada. As demais estão sendo atualizadas em segundo plano.")`; `spec/system/categorize_modal_spec.rb:38` | ✅ PASS |
| 14 | transação ou categoria de outro usuário → 404 | `spec/requests/transactions_spec.rb:781-782`, `:790-791` - `have_http_status(:not_found)`, `category_id be_nil` | ✅ PASS |
| 15 | sem a caixa "Criar regra para ...?" e sem `POST /category_rules` | `spec/requests/category_rules_spec.rb:18-20` - `not_to change(CategoryRule, :count)`, `have_http_status(:not_found)`; `spec/requests/transactions_spec.rb:671-672` - `stream("update", "rule_offer") be_nil`, `not_to include("Criar regra para")` | ✅ PASS |

**Status**: ✅ 25/25 ACs; 0 gaps; 0 spec-precision gaps.

---

## Edge Cases

- [x] `%`/`_` literais: `spec/services/categories/apply_to_matching_spec.rb:56-58` - "50%" não casa "500 REAIS", "A_" não casa "PAGTO AB" (o M4 morre).
- [x] A transação clicada também casa e continua `manual`: `spec/system/categorize_modal_spec.rb:40` - `have_attributes(category_id: category.id, category_source: "manual")` depois de o job rodar (`perform_enqueued_jobs`); e também `spec/services/categories/apply_to_matching_spec.rb:35`.
- [x] Só "Criar regra" cria a regra sem tocar nas outras: `spec/services/category_assignment_spec.rb:29` - `change(CategoryRule, :count).by(1).and not_have_enqueued_job(...)`; `spec/requests/transactions_spec.rb:694-695`.

---

## Discrimination Sensor

**Rodada 2**: o sensor rodou num `git worktree --detach` temporário (`<scratchpad>/wt2`, HEAD `35eb0fd`), montado no container com `docker compose -p financial-control run --rm -T -e RAILS_ENV=test web bundle exec rspec ...` rodado de dentro do worktree. O mount foi conferido com um arquivo marcador (`/app/MOUNT_MARKER_R2`). O worktree foi restaurado com `git checkout -- .` depois de cada mutação, conferido com `git status --porcelain` vazio, e removido no fim com `git worktree remove --force` + `prune`. O `git status --porcelain` do repositório real foi comparado por `diff` com o baseline salvo antes e ficou idêntico. A rodada 1 seguiu o mesmo procedimento (`<scratchpad>/wt`, HEAD `79096c2`).

| # | File:line | Mutation | Killed? (testes que falharam) |
| - | --------- | -------- | ----------------------------- |
| M1 | `app/javascript/controllers/visibility_controller.js:24` | `field.disabled = group.hidden` → `false` | ✅ Killed (`category_subcategory_spec.rb:4`) |
| M2 | `app/services/categories/apply_to_matching.rb:10` | remove `.uncategorized` | ✅ Killed (`apply_to_matching_spec.rb:29`) |
| M3 | `app/services/categories/apply_to_matching.rb:10` | `@user.transactions` → `Transaction` (sem escopo de usuário) | ✅ Killed (`apply_to_matching_spec.rb:38`) |
| M4 | `app/services/categories/apply_to_matching.rb:11` | remove `sanitize_sql_like` | ✅ Killed (`apply_to_matching_spec.rb:48`) |
| M5 | `app/services/categories/apply_to_matching.rb:12` | `category_source: "rule"` → `"manual"` | ✅ Killed (`apply_to_matching_spec.rb:17`, `apply_category_to_matching_job_spec.rb:6`) |
| M6 | `app/services/category_assignment.rb:20` | enfileira sempre (ignora `apply_to_similar`) | ✅ Killed (4: service `:17`, `:26`; request `:684`, `:692`) |
| M7 | `app/services/category_assignment.rb:34` | cria a regra sempre (ignora `create_rule`) | ✅ Killed (9) |
| M8 | `app/services/category_assignment.rb:32` | `ActiveRecord::Base.transaction do` → `begin` (sem rollback) | ✅ Killed (service `:47`, request `:711`) |
| M9 | `app/controllers/transactions_controller.rb:7` | `@queue` ignora `category_id=none` | ✅ Killed (request `:58`, `:87`, `:108`) |
| M10 | `app/controllers/transactions_controller.rb:57` | `category_ids` não trata `none` | ✅ Killed (request `:58`, `:87`, `:98`) |
| M11 | `app/services/category_assignment.rb:29` | guarda de padrão em branco só com `create_rule` | ✅ Killed (service blank/apply-only, request `:722`) |
| M12 | `app/views/transactions/update.turbo_stream.erb:1` | `if @queue` → `if false` (não remove a linha) | ✅ Killed (request `:664`) |
| M13 | `app/views/transactions/update.turbo_stream.erb:6` | `if @applying` → `if false` (sem aviso) | ✅ Killed (request `:698`, system `:17`) |
| M14 | `app/controllers/transactions_controller.rb:44` | falha sem Turbo `status: :see_other` → `:found` | ❌ Survived na rodada 1 → ✅ **Killed na rodada 2** (`transactions_spec.rb:731`) |
| M15 | `app/controllers/transactions_controller.rb:43` | falha Turbo `:unprocessable_content` → `:ok` | ✅ Killed (request `:711`, `:722`; system `:45`) |
| M16 | `app/javascript/controllers/modal_controller.js:27` | não fecha o modal no sucesso | ✅ Killed (system `:17`, `:63`) |
| M17 | `app/javascript/controllers/modal_controller.js:14` | não preenche "Padrão" | ✅ Killed (system `:17`) |
| M18 | `app/views/transactions/index.html.erb:9` | `filtering` conta `category_id=none` como filtro | ✅ Killed (request `:108`) |

| M19 | `app/services/category_assignment.rb:16` | mensagem de padrão em branco `errors.messages.blank` → `errors.messages.empty` ("não pode ficar vazio") | ✅ Killed, rodada 2 (4: `category_assignment_spec.rb[1:6]`, `[1:7]`, `[1:8]`; `transactions_spec.rb:722`) |
| M20 | `app/views/transactions/index.html.erb:13` | `selected_category = params[:category_id]` (ignora `@queue`, então `uncategorized=1` não marca `none`) | ✅ Killed, rodada 2 (`transactions_spec.rb:77`, `:452`) |
| M21 | `app/services/categories/apply_to_matching.rb:11` | `ILIKE` → `LIKE` (passa a diferenciar caixa) | ✅ Killed, rodada 2 (`apply_to_matching_spec.rb:17`, `apply_category_to_matching_job_spec.rb:6`) |
| M22 | `app/jobs/apply_category_to_matching_job.rb:6` | `perform` vira no-op (`= nil`) | ✅ Killed, rodada 2 (`apply_category_to_matching_job_spec.rb:6`, `categorize_modal_spec.rb:17`) |

**Sensor depth**: expandido (22 mutações em duas rodadas; a feature mexe em escrita em massa e em escopo por usuário).
**Result**: 22/22 killed. PASS ✅ (o M14 sobreviveu na rodada 1 e morre depois de `35eb0fd`)

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ |
| Surgical changes | ✅ (o `35eb0fd` mexe só em uma linha do controller, uma linha do spec e no `tasks.md`) |
| No scope creep | ✅ |
| Matches patterns | ✅ (service com `save`/`errors`, job com `discard_on`, padrão de turbo_stream) |
| Spec-anchored outcome check | ✅ 25/25 |
| Per-layer Coverage Expectation met | ✅ service/job 1:1 com dois usuários; request com caminho feliz, falhas, 404 e textos exatos; system com o fluxo do modal |
| Every test maps to a spec requirement | ✅ |
| Documented guidelines followed: `~/.claude/rules/principles.md`, `~/.claude/rules/cli.md`, memória rails-dev-exceptions | ✅ |

O N+1 da rodada 1 está resolvido em `app/controllers/transactions_controller.rb:10`.

---

## Gate Check

- **Gate command**: `docker compose run --rm -T -e RAILS_ENV=test web bundle exec rspec` + `docker compose run --rm -T web bundle exec rubocop` + `docker compose run --rm -T web bin/brakeman --no-pager -q`
- **Result**: 566 passed, 0 failed, 0 skipped (46.5 s), exit 0
- **RuboCop**: 150 files inspected, no offenses detected
- **Brakeman**: 0 warnings, 0 errors (relatório JSON com `--no-exit-on-warn`). O `bin/brakeman --no-pager -q` sai com exit 5 só por causa do `--ensure-latest` ("Brakeman 8.0.6 is not the latest version 8.1.0"). É uma questão de ambiente, anterior a esta feature.
- **Test count before feature**: 544 (tasks.md T1)
- **Test count after feature**: 566 (o T8 manteve 566; um assert novo num exemplo que já existia)
- **Delta**: +22 líquido (579 no pico; -13 em T7 por remover `CategoryRuleCreation` e `POST /category_rules`, como manda o AC 15)
- **Skipped tests**: none
- **Failures**: none

---

## Fix Plans

Nenhum. O Fix 1 da rodada 1 (assert de 303 sem Turbo) foi aplicado em `35eb0fd` e verificado (o M14 morre).

---

## Requirement Traceability Update

| Requirement | Previous Status | New Status |
| ----------- | --------------- | ---------- |
| SUBF-01 | ✅ Verified | ✅ Verified |
| FILN-01 | ✅ Verified | ✅ Verified |
| FILN-02 | ✅ Verified | ✅ Verified |
| MODL-01 | ✅ Verified | ✅ Verified |
| MODL-02 | ❌ Needs Fix | ✅ Verified |
| MODL-03 | ✅ Verified | ✅ Verified |

---

## Summary

**Overall**: ✅ PASS

**Spec-anchored check**: 25/25 ACs batem com o resultado do spec; 0 spec-precision gaps.
**Sensor**: 22/22 mutations killed (o M14 foi corrigido na rodada 2; M19 a M22 são novas).
**Gate**: 566 passed, 0 failed; RuboCop limpo; Brakeman 0 warnings.

**Issues found**: nenhum.

**Next steps**: a feature está pronta. Lição da rodada 1 já registrada (L-033); a rodada 2 não teve sinal novo.
