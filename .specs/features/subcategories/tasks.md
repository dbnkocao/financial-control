# Subcategorias Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Design**: `.specs/features/subcategories/design.md`
**Status**: Approved

---

## Test Coverage Matrix

> Gerado a partir do código, das guidelines e da spec; confirmar antes do Execute. Guidelines encontradas:
> - `~/.claude/rules/principles.md` (side effects em services/controllers, não callbacks)
> - `~/.claude/rules/cli.md` (comandos)
> - skill `rails-dev`, com as exceções da memória: RSpec + FactoryBot, bigint + FK, services
> - `.specs/STATE.md`: AD-001..AD-013
> - `.specs/features/import_formats/tasks.md` (Test Coverage Matrix da feature irmã, mesmo repositório)
>
> Piso: `spec/models/category_spec.rb`, `spec/requests/categories_spec.rb`, `spec/services/report_history_spec.rb`, `spec/services/monthly_report_spec.rb`, `spec/requests/reports_spec.rb`, `spec/requests/category_rules_spec.rb`, `spec/requests/transactions_spec.rb`.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------- | --------------------- | ----------------- | ------------ |
| Model (`Category` — associações, validações, callback de herança) | unit | Toda validação nova (mãe não é subcategoria, self-reference, filhos existentes), herança/cascade de `kind`, `.top_level`, `.grouped_for`, `.parent_options_for`, `#subcategory?`, `#select_label`; 1:1 com os ACs de modelo | `spec/models/category_spec.rb` | `docker compose run --rm web bundle exec rspec spec/models` |
| Service (`CategoryRemoval` alterado) | unit (com banco) | Cascade completo (subcategoria + mãe apagadas, transações de ambas nullificadas), e o caso hoje existente (subcategoria isolada) inalterado | `spec/services/category_removal_spec.rb` (novo) | `docker compose run --rm web bundle exec rspec spec/services` |
| Service (`MonthlyReport`, `ReportHistory` alterados) | unit (com banco) | Linha própria indentada por subcategoria, linha "stub" da mãe sem gasto direto, total sem duplicar, ordenação preservada (gasto desc. no mensal, nome no histórico); 1:1 com os ACs SUB-25..SUB-30 | `spec/services/monthly_report_spec.rb`, `spec/services/report_history_spec.rb` | `docker compose run --rm web bundle exec rspec spec/services` |
| Controller / rota / view (`categories`, `category_rules`, `transactions`, `reports`) | integration (request spec) | Toda rota afetada: caminho feliz, 422 de cada validação nova, 404 de mãe de outro usuário/inexistente, listagem indentada, seletor agrupado, confirmação de apagar com/sem subcategorias | `spec/requests/categories_spec.rb`, `spec/requests/category_rules_spec.rb`, `spec/requests/transactions_spec.rb`, `spec/requests/reports_spec.rb` | `docker compose run --rm web bundle exec rspec spec/requests` |
| Migration | none | - (build gate only) | - | build gate only |

## Gate Check Commands

> Gerado a partir de `~/.claude/rules/cli.md`, AD-009 e `import_formats/tasks.md` (mesmos comandos, mesmo repositório). Tudo roda no container `web`.

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | After tasks with unit tests only | `docker compose run --rm web bundle exec rspec spec/models spec/services` |
| Full | After tasks with integration tests | `docker compose run --rm web bundle exec rspec` |
| Build | After phase completion | `docker compose run --rm web bash -c "bundle exec rubocop -a && bin/brakeman --no-pager -q && bundle exec rspec"` |

---

## Execution Plan

Phases are ordered and run sequentially - each phase completes before the next begins, and tasks within a phase execute in order.

### Phase 1: Modelo e migração

```
T1 → T2 → T3
```

### Phase 2: Formulário e listagem de categorias

```
T3 → T4 → T5 → T6
```

### Phase 3: Remoção em cascata

```
T6 → T7
```

### Phase 4: Seletores agrupados (regras e transações)

Ambas partem de T3; não dependem uma da outra.

```
T3 → T8
T3 → T9
```

### Phase 5: Relatórios

Ambas partem de T3; T12 depende das duas; T13 fecha a feature dependendo de T7, T8, T9 e T12.

```
T3 → T10
T3 → T11
T10 → T12
T11 → T12
T7 → T13
T8 → T13
T9 → T13
T12 → T13
```

---

## Task Breakdown

### T1: Migração `parent_id` em `categories`

**What**: Cria a migração `AddParentToCategories` (`add_reference :categories, :parent, foreign_key: { to_table: :categories }, null: true`), roda `bin/rails db:migrate` no container e atualiza `db/schema.rb`.
**Where**: `db/migrate/*_add_parent_to_categories.rb`, `db/schema.rb`
**Depends on**: None
**Reuses**: Padrão de migração sem backfill já usado em `import_formats` (sistema fora de produção)
**Requirement**: SUB-01

**Tools**:
- MCP: NONE
- Skill: NONE

**Done when**:
- [x] Migração criada e aplicada (`db/schema.rb` mostra `parent_id` bigint com FK e índice em `categories`)
- [x] `bin/rails db:migrate:status` mostra a migração como `up`

**Tests**: none
**Gate**: build

---

### T2: Associação, validações e herança de `kind` em `Category`

**What**: Adiciona `belongs_to :parent`, `has_many :subcategories, dependent: :destroy, inverse_of: :parent`, `scope :top_level`, `before_validation :inherit_kind_from_parent`, e as 3 validações (`parent_is_top_level`, `parent_is_not_self`, `cannot_become_subcategory_with_children`) descritas no design.
**Where**: `app/models/category.rb`
**Depends on**: T1
**Reuses**: Padrão de validação custom já usado no model (`validates`/`validate` privados)
**Requirement**: SUB-06, SUB-07, SUB-08, SUB-09, SUB-14

**Tools**:
- MCP: NONE
- Skill: NONE

**Done when**:
- [x] `belongs_to :parent`/`has_many :subcategories` funcionam (`dependent: :destroy`)
- [x] Criar subcategoria com `parent_id` de categoria top-level herda o `kind` da mãe, mesmo se um `kind` diferente for enviado
- [x] `parent_id` apontando para uma subcategoria é inválido (mensagem "não pode ser uma subcategoria")
- [x] `parent_id == id` é inválido (mensagem "não pode ser a própria categoria")
- [x] Categoria com subcategorias não pode ganhar `parent_id` (mensagem "não pode virar subcategoria porque já tem subcategorias")
- [x] Gate check passa: `docker compose run --rm web bundle exec rspec spec/models`
- [x] Contagem de exemplos aumenta (sem exclusão silenciosa) em `spec/models/category_spec.rb`

**Tests**: unit
**Gate**: quick

---

### T3: `Category.grouped_for`, `.parent_options_for`, `#subcategory?`, `#select_label`

**What**: Adiciona os 4 métodos de agrupamento/exibição descritos no design (`grouped_for(user)`, `parent_options_for(user, excluding:)`, `#subcategory?`, `#select_label`), com testes unitários cobrindo ordenação (top-level primeiro, subcategorias logo depois, mesma mãe) e o prefixo "— ".
**Where**: `app/models/category.rb`
**Depends on**: T2
**Reuses**: `.ordered` (já existe)
**Requirement**: SUB-19, SUB-20, SUB-05

**Tools**:
- MCP: NONE
- Skill: NONE

**Done when**:
- [x] `Category.grouped_for(user)` retorna top-level (via `.ordered`) intercalados com as próprias subcategorias (via `.ordered`) logo após cada um
- [x] `Category.parent_options_for(user, excluding:)` retorna só top-level do usuário, excluindo o próprio registro, mesmo formato de `[[nome, id]]` de `kind_options`
- [x] `#subcategory?` e `#select_label` (`"— nome"` vs `"nome"`) cobertos
- [x] Gate check passa: `docker compose run --rm web bundle exec rspec spec/models`
- [x] Test count: contagem de `category_spec.rb` aumenta em pelo menos 4 exemplos novos

**Tests**: unit
**Gate**: quick

**Commit**: `feat(categories): add parent_id hierarchy with kind inheritance to Category`

---

### T4: Campo de categoria-mãe no formulário, com `kind` escondido via Stimulus

**What**: Adiciona o campo `parent_id` (choices de `Category.parent_options_for`) ao `_form.html.erb`, com `data: { controller: "visibility" }` no `form_with`, `data-visibility-target="select"` no select de `parent_id`, e o campo `kind` envolto num `div data-visibility-target="group" data-visibility-show-value=""`.
**Where**: `app/views/categories/_form.html.erb`
**Depends on**: T3
**Reuses**: `visibility_controller.js` (já ajustado nesta sessão para `showValue !== undefined`), `field_tag`
**Requirement**: SUB-01, SUB-02, SUB-05

**Tools**:
- MCP: NONE
- Skill: NONE

**Done when**:
- [x] `GET /categories/new` e `GET /categories/:id/edit` mostram o campo "Categoria-mãe", listando só categorias top-level do usuário (não outro usuário, não subcategorias)
- [x] Campo `kind` fica escondido quando uma mãe é escolhida (manual: abrir `/categories/new`, escolher uma mãe, ver o campo Tipo sumir)
- [x] Formatos existente (Formatos, csv/pdf) continua funcionando sem regressão (o ajuste do controller foi retrocompatível)
- [x] Gate check passa: `docker compose run --rm web bundle exec rspec spec/requests/categories_spec.rb`
- [x] Test count: `categories_spec.rb` ganha pelo menos 2 exemplos novos (campo presente em new e em edit, com as choices corretas)

**Tests**: integration
**Gate**: full

---

### T5: `parent_id` em `categories_controller#create`/`#update`, com 404 cross-user e cascade de `kind`

**What**: `category_params` passa a incluir `:parent_id`; `create`/`update` resolvem `parent_id` via `Current.user.categories.find` (404 se ausente/outro usuário) antes de atribuir `@category.parent`; `update` roda `@category.subcategories.update_all(kind: @category.kind) if @category.saved_change_to_kind?` após salvar com sucesso.
**Where**: `app/controllers/categories_controller.rb`
**Depends on**: T4
**Reuses**: Padrão de `import_format_id` em `AccountsController#create`
**Requirement**: SUB-01, SUB-04, SUB-10, SUB-11, SUB-12, SUB-13, SUB-14, SUB-15

**Tools**:
- MCP: NONE
- Skill: NONE

**Done when**:
- [x] `POST /categories` com `parent_id` válido salva com o `kind` do pai, ignora `kind` submetido, 302 para `/categories`
- [x] `POST /categories` com `parent_id` em branco continua top-level como hoje
- [x] `POST /categories` com `parent_id` de categoria de outro usuário ou inexistente responde 404
- [x] `PATCH /categories/:id` reparent: `parent_id` válido salva e atualiza `kind`; `parent_id == self` responde 422 "não pode ser a própria categoria"; categoria com subcategorias tentando ganhar `parent_id` responde 422; `parent_id` de subcategoria responde 422 "não pode ser uma subcategoria"
- [x] Mudança de `kind` numa categoria-mãe (direta, sem mexer em `parent_id`) cascade para todas as subcategorias na mesma request
- [x] Gate check passa: `docker compose run --rm web bundle exec rspec spec/requests/categories_spec.rb`
- [x] Test count: `categories_spec.rb` ganha pelo menos 8 exemplos novos (create: 3, update/reparent: 5)

**Tests**: integration
**Gate**: full

---

### T6: Listagem indentada em `/categories`, com confirmação de apagar dinâmica

**What**: `index` passa a usar `Current.user.categories.top_level.ordered.includes(:subcategories).page(params[:page])`; a view renderiza, para cada top-level, sua linha e em seguida uma linha por subcategoria (indentada, `select_label`); adiciona `category_delete_confirm(category)` em `ApplicationHelper` e usa nas duas linhas.
**Where**: `app/controllers/categories_controller.rb`, `app/views/categories/index.html.erb`, `app/helpers/application_helper.rb`
**Depends on**: T5
**Reuses**: `table_tag`, `pagination_tag`, `link_button_tag`, `action_button_tag`
**Requirement**: SUB-16, SUB-17, SUB-18, SUB-13

**Tools**:
- MCP: NONE
- Skill: NONE

**Done when**:
- [x] `/categories` lista top-level e, indentadas logo abaixo, as próprias subcategorias, ambas na ordem de `.ordered`
- [x] Nome da subcategoria vem prefixado "— " na coluna Nome
- [x] Paginação nunca separa uma mãe das próprias subcategorias entre páginas (20 grupos de topo por página, não 20 linhas soltas)
- [x] Editar/Apagar funcionam igual pra subcategoria
- [x] Texto de confirmação de apagar muda quando a categoria tem subcategorias (aviso de cascade) vs. quando não tem (texto atual inalterado)
- [x] Gate check passa: `docker compose run --rm web bundle exec rspec spec/requests/categories_spec.rb`
- [x] Test count: `categories_spec.rb` ganha pelo menos 5 exemplos novos (listagem indentada: 2, paginação por grupo: 1, confirmação: 2)

**Tests**: integration
**Gate**: full

**Commit**: `feat(categories): add subcategory parent field, grouped listing and confirm text`

---

### T7: Cascade em `CategoryRemoval`

**What**: Reescreve `CategoryRemoval#remove` para, dentro da mesma transação, nullificar transações e destruir cada subcategoria antes de fazer o mesmo para a própria categoria (extrai o passo nullify+destroy pra um método privado reusado nos dois casos).
**Where**: `app/services/category_removal.rb`, `spec/services/category_removal_spec.rb` (novo)
**Depends on**: T6
**Reuses**: Comportamento atual de nullify+destroy
**Requirement**: SUB-21, SUB-22, SUB-23, SUB-24

**Tools**:
- MCP: NONE
- Skill: NONE

**Done when**:
- [x] Apagar uma mãe com subcategorias apaga as subcategorias também e nullifica `category_id`/`category_source` das transações de ambas
- [x] Apagar uma subcategoria isolada só afeta as próprias transações, mãe e transações da mãe continuam intactas
- [x] `category_rules` da mãe e das subcategorias cascateadas são destruídas também (via `dependent: :destroy` já existente em `Category`)
- [x] Tudo dentro de uma única transação (rollback se algo falhar)
- [x] Gate check passa: `docker compose run --rm web bundle exec rspec spec/services/category_removal_spec.rb spec/requests/categories_spec.rb`
- [x] Test count: `category_removal_spec.rb` novo com pelo menos 4 exemplos; `categories_spec.rb` ganha pelo menos 2 exemplos (DELETE em cascade)

**Tests**: unit + integration
**Gate**: full

**Commit**: `feat(categories): cascade subcategory removal when deleting a parent`

---

### T8: Seletor agrupado em `category_rules`

**What**: Troca `Current.user.categories.ordered` por `Category.grouped_for(Current.user)` nas 3 actions (`create`, `edit`, `update`) de `CategoryRulesController`; troca `category.name` por `category.select_label` no `.map` de `category_rules/_form.html.erb`.
**Where**: `app/controllers/category_rules_controller.rb`, `app/views/category_rules/_form.html.erb`
**Depends on**: T3
**Reuses**: `Category.grouped_for`
**Requirement**: SUB-19, SUB-20

**Tools**:
- MCP: NONE
- Skill: NONE

**Done when**:
- [x] Select de categoria em regras (novo e editar) lista top-level e subcategorias na ordem de `grouped_for`, subcategoria com "— " prefixado
- [x] Escolher uma subcategoria salva exatamente ela na regra (nunca a mãe)
- [x] Gate check passa: `docker compose run --rm web bundle exec rspec spec/requests/category_rules_spec.rb`
- [x] Test count: `category_rules_spec.rb` ganha pelo menos 2 exemplos novos

**Tests**: integration
**Gate**: full

---

### T9: Seletor agrupado em `transactions`

**What**: Troca `Current.user.categories.ordered` por `Category.grouped_for(Current.user)` em `index`/`update` de `TransactionsController`; troca `category.name` por `category.select_label` no `.map` de `transactions/_transaction.html.erb`.
**Where**: `app/controllers/transactions_controller.rb`, `app/views/transactions/_transaction.html.erb`
**Depends on**: T3
**Reuses**: `Category.grouped_for`
**Requirement**: SUB-19, SUB-20

**Tools**:
- MCP: NONE
- Skill: NONE

**Done when**:
- [x] Select de categoria na fila/lista de transações lista top-level e subcategorias na ordem de `grouped_for`, subcategoria com "— " prefixado
- [x] Categorizar manualmente com uma subcategoria salva exatamente ela na transação
- [x] Gate check passa: `docker compose run --rm web bundle exec rspec spec/requests/transactions_spec.rb`
- [x] Test count: `transactions_spec.rb` ganha pelo menos 2 exemplos novos

**Tests**: integration
**Gate**: full

**Commit**: `feat(categories): use grouped category options in rules and transactions selects`

---

### T10: `category_rows` com stub de mãe em `MonthlyReport`

**What**: Reescreve `MonthlyReport#category_rows` para incluir, além das categorias com gasto direto, qualquer mãe sem gasto direto cuja subcategoria tenha gasto (linha "stub", `Row.new(parent, nil)`), agrupando top-level seguido das próprias subcategorias, mantendo o critério de ordenação por gasto descendente dentro de cada grupo de irmãos.
**Where**: `app/services/monthly_report.rb`
**Depends on**: T3
**Reuses**: `Row = Data.define(:category, :spent_cents)` (já existe), `#subcategory?`
**Requirement**: SUB-25, SUB-26, SUB-27, SUB-29

**Tools**:
- MCP: NONE
- Skill: NONE

**Done when**:
- [x] Subcategoria com gasto no mês aparece como `Row` própria, nunca somada na linha da mãe
- [x] Mãe com gasto direto zero mas subcategoria com gasto ganha uma `Row` stub (`spent_cents: nil`)
- [x] Nem mãe nem subcategoria aparecem quando nenhuma das duas tem gasto no mês
- [x] `total_cents` continua correto (soma tudo, mãe contada uma vez, stub soma 0 via `.sum(&:spent_cents)` tratando `nil` como 0 — ajustar `total_cents` para usar `(row.spent_cents || 0)`)
- [x] Gate check passa: `docker compose run --rm web bundle exec rspec spec/services/monthly_report_spec.rb`
- [x] Test count: `monthly_report_spec.rb` ganha pelo menos 4 exemplos novos

**Tests**: unit
**Gate**: quick

---

### T11: `category_rows` com stub de mãe em `ReportHistory`

**What**: Reescreve `ReportHistory#category_rows` (privado) para incluir, além das categorias com gasto direto em qualquer mês da janela, qualquer mãe sem gasto direto cuja subcategoria tenha gasto em algum mês (linha "stub", categoria pura sem valor associado — `cell_cents`/`total_cents` já retornam corretamente para ela sem mudança), agrupando top-level seguido das próprias subcategorias, mantendo a ordenação por nome dentro de cada grupo de irmãos.
**Where**: `app/services/report_history.rb`
**Depends on**: T3
**Reuses**: `#rows`, `#cell_cents`, `#total_cents` (inalterados)
**Requirement**: SUB-25, SUB-26, SUB-28, SUB-30

**Tools**:
- MCP: NONE
- Skill: NONE

**Done when**:
- [x] Subcategoria com gasto em qualquer mês da janela aparece como linha própria em `#rows`
- [x] Mãe sem gasto direto em nenhum mês da janela mas com subcategoria de gasto aparece como linha stub (células em branco em todo mês, via `cell_cents` retornando `nil` como já faz hoje)
- [x] `#total_cents` de cada mês continua batendo com `MonthlyReport#total_cents` do mesmo mês (mesma asserção cruzada que já existe no spec)
- [x] Gate check passa: `docker compose run --rm web bundle exec rspec spec/services/report_history_spec.rb`
- [x] Test count: `report_history_spec.rb` ganha pelo menos 3 exemplos novos

**Tests**: unit
**Gate**: quick

**Commit**: `feat(reports): show subcategories as indented rows with parent stub context`

---

### T12: Views de relatório — indentação, `select_label` e célula em branco no stub

**What**: `reports/show.html.erb` usa `row.category&.select_label`, aplica `pl-8` quando `row.category&.subcategory?`, e renderiza nome sem link e sem valor (célula em branco) quando `row.spent_cents.nil?` (stub). `reports/index.html.erb` usa `category&.select_label` e `pl-8` quando `category&.subcategory?` (nenhuma mudança de lógica de célula, já trata `nil` como branco).
**Where**: `app/views/reports/show.html.erb`, `app/views/reports/index.html.erb`
**Depends on**: T10, T11
**Reuses**: `money`, `spending_transactions_path` (inalterados)
**Requirement**: SUB-25, SUB-27, SUB-30

**Tools**:
- MCP: NONE
- Skill: NONE

**Done when**:
- [x] `/reports/aaaa-mm`: subcategoria aparece indentada com "— " prefixado; linha stub da mãe aparece sem link e sem valor (não "R$ 0,00")
- [x] `/reports`: subcategoria aparece indentada com "— " prefixado em todas as colunas de mês
- [x] Clicar no valor de uma linha de subcategoria usa `spending_transactions_path` normalmente
- [x] Gate check passa: `docker compose run --rm web bundle exec rspec spec/requests/reports_spec.rb`
- [x] Test count: `reports_spec.rb` ganha pelo menos 4 exemplos novos (show: 2, index: 2)

**Tests**: integration
**Gate**: full

**Commit**: `feat(reports): render subcategory rows indented in monthly and history views`

---

### T13: Suíte completa e verificação final

**What**: Roda a suíte completa, `rubocop -a` e `bin/brakeman --no-pager -q`; corrige qualquer quebra de spec existente causada pela hierarquia (ex.: specs de `category_rules`/`transactions` que assumiam lista plana de categorias); confirma manualmente o fluxo (criar subcategoria, categorizar transação nela, ver linha indentada no relatório mensal e no histórico, apagar mãe em cascade).
**Where**: repositório inteiro (sem novo código de produção, só correções pontuais se algo quebrar)
**Depends on**: T7, T8, T9, T12
**Reuses**: N/A
**Requirement**: Todos SUB-01..SUB-30

**Tools**:
- MCP: NONE
- Skill: NONE

**Done when**:
- [x] `docker compose run --rm web bundle exec rspec` — 0 falhas
- [x] `docker compose run --rm web bundle exec rubocop -a` — sem ofensas
- [x] `docker compose run --rm web bin/brakeman --no-pager -q` — sem warnings novos
- [x] Fluxo manual conferido: criar subcategoria, categorizar transação nela, ver linha indentada em `/reports` e `/reports/aaaa-mm`, apagar mãe e confirmar cascade (via specs de request: `categories_spec.rb`, `transactions_spec.rb`, `reports_spec.rb`, `category_removal_spec.rb` — sem acesso a browser neste batch)

**Tests**: none (gate de build cobre)
**Gate**: build

---

## Phase Execution Map

Phases run in sequence (1 → 2 → 3 → 4 → 5); tasks within a phase run in the order listed. Arrows below are the true dependency graph, matching each task's `Depends on` exactly (used for the cross-check, not just phase order):

```
T1 → T2
T2 → T3
T3 → T4
T4 → T5
T5 → T6
T6 → T7
T3 → T8
T3 → T9
T3 → T10
T3 → T11
T10 → T12
T11 → T12
T7 → T13
T8 → T13
T9 → T13
T12 → T13
```

Execution is strictly sequential - there is no intra-phase parallelism. A single agent (or batch worker) works one task at a time, in order.

13 tasks total, which is above the ~8-task single-batch threshold — per the skill's Sub-Agent Delegation rules, this triggers an offer to split into 2 batch sub-agents (e.g. Batch A: Phases 1-3, T1-T7; Batch B: Phases 4-5, T8-T13), offer-then-confirm before dispatching.

---

## Task Granularity Check

| Task | Scope | Status |
| ---- | ----- | ------ |
| T1: Migração `parent_id` | 1 migration + schema | ✅ Granular |
| T2: Associação/validações/herança | 1 model, 1 concern of behavior | ✅ Granular |
| T3: Métodos de agrupamento/exibição | 1 model, 4 related methods (mesma responsabilidade: exibição hierárquica) | ✅ Granular (cohesive) |
| T4: Campo de mãe no form | 1 view | ✅ Granular |
| T5: `parent_id` no controller | 1 controller, 2 actions | ✅ Granular |
| T6: Listagem indentada | 1 controller action + 1 view + 1 helper | ✅ Granular (cohesive) |
| T7: Cascade em `CategoryRemoval` | 1 service | ✅ Granular |
| T8: Seletor em `category_rules` | 1 controller + 1 view | ✅ Granular |
| T9: Seletor em `transactions` | 1 controller + 1 view | ✅ Granular |
| T10: Stub em `MonthlyReport` | 1 service | ✅ Granular |
| T11: Stub em `ReportHistory` | 1 service | ✅ Granular |
| T12: Views de relatório | 2 views (mesma responsabilidade: exibição hierárquica) | ✅ Granular (cohesive) |
| T13: Suíte e verificação final | repo-wide, sem novo código de produção | ✅ Granular (task de fechamento, padrão já usado em `import_formats`) |

---

## Diagram-Definition Cross-Check

| Task | Depends On (task body) | Diagram Shows | Status |
| ---- | ----------------------- | -------------- | ------ |
| T1 | None | None | ✅ Match |
| T2 | T1 | T1 → T2 | ✅ Match |
| T3 | T2 | T2 → T3 | ✅ Match |
| T4 | T3 | T3 → T4 | ✅ Match |
| T5 | T4 | T4 → T5 | ✅ Match |
| T6 | T5 | T5 → T6 | ✅ Match |
| T7 | T6 | T6 → T7 | ✅ Match |
| T8 | T3 | T3 → T8 | ✅ Match |
| T9 | T3 | T3 → T9 | ✅ Match |
| T10 | T3 | T3 → T10 | ✅ Match |
| T11 | T3 | T3 → T11 | ✅ Match |
| T12 | T10, T11 | T10 → T12, T11 → T12 | ✅ Match |
| T13 | T7, T8, T9, T12 | T7 → T13, T8 → T13, T9 → T13, T12 → T13 | ✅ Match |

---

## Test Co-location Validation

| Task | Code Layer Created/Modified | Matrix Requires | Task Says | Status |
| ---- | ---------------------------- | ---------------- | ---------- | ------ |
| T1: Migração | Migration | none | none | ✅ OK |
| T2: Associação/validações | Model | unit | unit | ✅ OK |
| T3: Agrupamento/exibição | Model | unit | unit | ✅ OK |
| T4: Campo de mãe no form | Controller/rota (via view renderizada por `new`/`edit`, já existentes) | integration | integration | ✅ OK |
| T5: `parent_id` no controller | Controller/rota | integration | integration | ✅ OK |
| T6: Listagem indentada | Controller/rota + view | integration | integration | ✅ OK |
| T7: Cascade em `CategoryRemoval` | Service | unit | unit + integration | ✅ OK (excede o mínimo, service + request spec de DELETE) |
| T8: Seletor em `category_rules` | Controller/rota | integration | integration | ✅ OK |
| T9: Seletor em `transactions` | Controller/rota | integration | integration | ✅ OK |
| T10: Stub em `MonthlyReport` | Service | unit | unit | ✅ OK |
| T11: Stub em `ReportHistory` | Service | unit | unit | ✅ OK |
| T12: Views de relatório | Controller/rota (via view renderizada pela request) | integration | integration | ✅ OK |
| T13: Verificação final | N/A (gate de build) | none | none | ✅ OK |
