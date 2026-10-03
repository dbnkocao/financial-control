# Categorization Modal Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/categorization_modal/spec.md`
**Design**: não há arquivo próprio. Nenhum padrão novo além do modal; as decisões ficam abaixo.
**Status**: Implemented, pending Verifier

### Decisões desta feature

- **Subcategoria.** `visibility_controller.js` passa a desabilitar os `select`/`input`/`textarea` do grupo escondido e reabilitar ao mostrar. O servidor não muda.
- **Filtro.** `category_id=none` ou `uncategorized=1` ligam `@queue`. `category_ids` devolve `nil` com `none`. O select ganha a opção "Sem categoria" (valor `none`); o hidden `uncategorized` do formulário sai.
- **Aplicação em massa.** `ApplyCategoryToMatchingJob.perform_later(user, pattern, category)` chama `Categories::ApplyToMatching`. Casamento por `LOWER(description) LIKE` com `sanitize_sql_like`, só `user.transactions.uncategorized`, `category_source: :rule`.
- **Orquestração.** `CategoryAssignment` (`app/services`) categoriza a transação, cria a regra se pedido e enfileira o job se pedido, tudo numa transação de banco; o job é enfileirado depois do commit. Falha (padrão em branco ou regra duplicada) deixa `errors` e nada é gravado.
- **Modal.** Um `<dialog>` nativo por página em `transactions/index.html.erb`, controlado por `modal_controller.js` (Stimulus). O botão "Categorizar" de cada linha carrega `data-modal-action-value` (URL do PATCH), `data-modal-description-value` e a categoria atual. O form do dialog faz `PATCH /transactions/:id` via Turbo; o turbo_stream atualiza a linha, escreve o aviso em `#flash_area` e fecha o dialog.
- **Remoção.** Sai `POST /category_rules`, `CategoryRulesController#create`, `category_rules/new`, `create.turbo_stream`, `create_failed.turbo_stream`, `_offer` e `CategoryRuleCreation`. `_form` e `edit/update/destroy` ficam.

---

## Test Coverage Matrix

> Guidelines encontradas: `~/.claude/rules/cli.md`, `~/.claude/rules/principles.md`, skill `rails-dev` com exceções da memória (RSpec + FactoryBot, bigint + FK, services), `.specs/STATE.md`, `.specs/LESSONS.md`.
>
> Lições aplicadas: L-028 (spec por action), L-029 (404 por action), L-030 (todo param nos links de paginação), L-031 (filtro inválido).
>
> Piso: `spec/requests/transactions_spec.rb`, `spec/requests/category_rules_spec.rb`, `spec/services/category_rule_creation_spec.rb`, `spec/jobs/import_job_spec.rb`, `spec/system/*`.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Service / job | unit | 1:1 com os ACs; cada edge case listado; dois usuários | `spec/services/**`, `spec/jobs/**` | `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec spec/services spec/jobs` |
| Controller / view | request | toda rota tocada: caminho feliz, cada falha, 404, textos exatos | `spec/requests/**/*_spec.rb` | `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec spec/requests` |
| Stimulus / modal | system | fluxo no navegador | `spec/system/**/*_spec.rb` | `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec spec/system` |

## Gate Check Commands

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | Tarefas só com service/job | `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec spec/services spec/jobs` |
| Full | Tarefas com request ou system spec | `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec` |
| Build | Fim de fase | `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec` + `docker compose exec -T web bundle exec rubocop` + `docker compose exec -T web bin/brakeman --no-pager -q` |

---

## Execution Plan

### Phase 1: Correção e filtro

```
T1 → T2
```

### Phase 2: Aplicação em massa

T3 vem da fase 1.

```
T2 → T3 → T4 → T5
```

### Phase 3: Modal

T5 vem da fase 2.

```
T5 → T6 → T7
```

### Phase 4: Correções do Verifier

```
T7 → T8
```

---

## Task Breakdown

### T1: Salvar subcategoria escolhendo a mãe

**What**: Desabilitar os campos do grupo escondido em `visibility_controller.js` para o envio não ser bloqueado.
**Where**: `app/javascript/controllers/visibility_controller.js`
**Depends on**: None
**Reuses**: `spec/system/import_format_fields_spec.rb` (padrão de system spec do visibility)
**Requirement**: SUBF-01

**Tools**:

- MCP: NONE
- Skill: `rails-dev`

**Done when**:

- [x] System spec: em "Nova categoria", escolher a mãe esconde e desabilita "Tipo"; salvar cria a subcategoria com o tipo da mãe; voltar ao branco reabilita "Tipo".
- [x] O system spec falha antes do fix e passa depois.
- [x] Gate check passes: `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec`
- [x] Test count: 544 exemplos, nenhum removido.

**Tests**: system
**Gate**: full

**Commit**: `fix(categories): disable hidden kind field so subcategory saves`

---

### T2: Opção "Sem categoria" no filtro

**What**: Remover os dois botões e o hidden `uncategorized`; adicionar a opção `none` ao select; `@queue` por `category_id=none` ou `uncategorized=1`.
**Where**: `app/views/transactions/index.html.erb`, `app/controllers/transactions_controller.rb`
**Depends on**: T1
**Reuses**: `Transaction.filtered`, `spec/requests/transactions_spec.rb`
**Requirement**: FILN-01, FILN-02

**Tools**:

- MCP: NONE
- Skill: `rails-dev`

**Done when**:

- [x] Request specs cobrem AC 1-7 do filtro, com as opções exatas `["Todas", "Sem categoria", ...]`, paginação com `category_id=none`, `uncategorized=1` marcando o select e "Limpar filtros" para `/transactions`.
- [x] Os asserts antigos dos botões e do hidden `uncategorized` foram atualizados à nova spec (sem enfraquecer).
- [x] Gate check passes: `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec`
- [x] Test count: 544 → 551 exemplos; 2 asserts antigos reescritos à nova spec (Limpar filtros agora vai a /transactions, uncategorized não é mais hidden).

**Tests**: request
**Gate**: full

**Commit**: `feat(transactions): filter uncategorized from the category select`

---

### T3: Job de aplicação em massa

**What**: `Categories::ApplyToMatching` e `ApplyCategoryToMatchingJob`.
**Where**: `app/services/categories/apply_to_matching.rb`, `app/jobs/apply_category_to_matching_job.rb`
**Depends on**: T2
**Reuses**: `app/jobs/import_job.rb`, `CategoryRuleCreation#apply_to_uncategorized`
**Requirement**: MODL-01

**Tools**:

- MCP: NONE
- Skill: `rails-dev`

**Done when**:

- [x] Spec do service: categoriza só as sem categoria do usuário cuja descrição contém o padrão (sem diferenciar maiúsculas), com `category_source: rule`; não toca categorizadas nem transações de outro usuário; `%` e `_` literais.
- [x] Spec do job: `perform` delega ao service; `discard_on ActiveJob::DeserializationError`.
- [x] Gate check passes: `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec spec/services spec/jobs`
- [x] Test count: +6 exemplos (service 4, job 2), nenhum removido.

**Tests**: unit
**Gate**: quick

**Commit**: `feat(categorization): add job to categorize matching transactions`

---

### T4: Serviço de atribuição

**What**: `CategoryAssignment` categoriza, cria a regra e enfileira o job conforme os checkboxes.
**Where**: `app/services/category_assignment.rb`
**Depends on**: T3
**Reuses**: `Transaction#categorize_manually`, `CategoryRule`, `ApplyCategoryToMatchingJob`
**Requirement**: MODL-02

**Tools**:

- MCP: NONE
- Skill: `rails-dev`

**Done when**:

- [x] Spec cobre as 4 combinações dos checkboxes: categoria `manual` sempre; regra só com "Criar regra"; job enfileirado só com "Aplicar".
- [x] Regra duplicada e padrão em branco (com algum checkbox) retornam falha com mensagem, nada gravado, job não enfileirado.
- [x] Gate check passes: `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec spec/services spec/jobs`
- [x] Test count: 158 → 167 exemplos de service/job, nenhum removido.

**Tests**: unit
**Gate**: quick

**Commit**: `feat(categorization): add category assignment with optional rule and bulk apply`

---

### T5: Controller de transações usa a atribuição

**What**: `TransactionsController#update` recebe `category_id`, `create_rule`, `apply_to_similar`, `pattern`, delega a `CategoryAssignment` e responde 422 na falha.
**Where**: `app/controllers/transactions_controller.rb`, `app/views/transactions/update.turbo_stream.erb`
**Depends on**: T4
**Reuses**: `CategoryAssignment`; `spec/requests/transactions_spec.rb`
**Requirement**: MODL-02, MODL-03

**Tools**:

- MCP: NONE
- Skill: `rails-dev`

**Done when**:

- [x] Request specs: PATCH nas 4 combinações (regra criada ou não, job enfileirado ou não, `category_source: manual`), 422 por regra duplicada e por padrão em branco sem gravar nada, 404 com transação ou categoria de outro usuário, aviso exato de AC 13, linha removida na fila (AC 11) e atualizada fora dela (AC 12).
- [x] Gate check passes: `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec`
- [x] Test count: 551 → 573 exemplos; o spec da oferta de regra no PATCH foi substituído (AC 15).

**Tests**: request
**Gate**: full

**Commit**: `feat(transactions): categorize with optional rule and bulk apply`

---

### T6: Modal de categorização

**What**: Botão "Categorizar" por linha, `<dialog>` na página e `modal_controller.js`; sai o select inline.
**Where**: `app/views/transactions/_transaction.html.erb`, `app/views/transactions/index.html.erb`, `app/javascript/controllers/modal_controller.js`
**Depends on**: T5
**Reuses**: `app/javascript/controllers/disclosure_controller.js`, `button_classes`
**Requirement**: MODL-03

**Tools**:

- MCP: NONE
- Skill: `rails-dev`

**Done when**:

- [x] Request spec: a lista mostra "Categorizar" por linha e o dialog com "Categoria", "Padrão", "Criar regra", "Aplicar às outras transações sem categoria com o mesmo padrão" e "Salvar".
- [x] System spec: abrir o modal, escolher categoria, marcar os dois checkboxes, salvar; a linha some na fila, o modal fecha, a regra existe e o job foi processado.
- [x] Gate check passes: `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec`
- [x] Test count: 573 → 579 exemplos; selectors de `tbody select` movidos para o select do dialog e o main_journey passou a usar o modal.

**Tests**: request, system
**Gate**: full

**Commit**: `feat(transactions): categorize through a modal`

---

### T7: Remover a oferta de regra antiga

**What**: Remover `POST /category_rules`, `create`, `new`, os turbo_streams, `_offer` e `CategoryRuleCreation`, com os specs que só serviam a eles.
**Where**: `config/routes.rb`, `app/controllers/category_rules_controller.rb`, `app/services/category_rule_creation.rb`
**Depends on**: T6
**Reuses**: `spec/requests/category_rules_spec.rb`
**Requirement**: MODL-03

**Tools**:

- MCP: NONE
- Skill: `rails-dev`

**Done when**:

- [x] `POST /category_rules` não existe mais (spec: `ActionController::RoutingError` ou 404) e `edit/update/destroy` seguem passando.
- [x] Nenhuma referência a `CategoryRuleCreation`, `rule_offer` ou `category_rules/_offer` no código (`rg`).
- [x] Gate check passes (build): rspec + rubocop + brakeman.
- [x] Test count: 579 → 566 exemplos: removidos os specs de `CategoryRuleCreation` e os 7 de `POST /category_rules`, trocados por 1 de rota inexistente (404).

**Tests**: request
**Gate**: build

**Commit**: `refactor(category_rules): drop the rule offer replaced by the modal`

---

### T8: Correções da rodada 1 do Verifier

**What**: Assertar o status 303 no PATCH sem Turbo que falha (mutante M14) e pré-carregar `category` na lista (N+1 da coluna Categoria).
**Where**: `spec/requests/transactions_spec.rb`
**Depends on**: T7
**Reuses**: `spec/requests/transactions_spec.rb`
**Requirement**: MODL-02, MODL-03

**Tools**:

- MCP: NONE
- Skill: `rails-dev`

**Done when**:

- [x] O exemplo "redirects back with the error as an alert without Turbo" asserta `have_http_status(:see_other)`.
- [x] `TransactionsController#index` usa `includes(:account, :category)`.
- [x] Gate check passes: `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec`
- [x] Test count: 566 → 566, nenhum removido.

**Tests**: request
**Gate**: full

**Commit**: `fix(transactions): assert see_other on failed assignment and preload category`
