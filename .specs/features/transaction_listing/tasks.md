# Transaction Listing Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/transaction_listing/spec.md`
**Design**: não há arquivo próprio. Nenhum padrão novo; as decisões ficam abaixo.
**Status**: Done

### Decisões desta feature

- **Filtros sem gem.** Consultas em scopes de `Transaction`, encadeadas por `Transaction.filtered`, que já recebe `uncategorized`, `month` e `category_id`. Passa a receber também `category_ids`, `account_id`, `description`, `from` e `to`.
- **Descrição.** `Transaction.description_matching(term)` faz `unaccent(transactions.description) ILIKE unaccent(?)` com `%termo%`, usando `sanitize_sql_like` para `%` e `_` literais. Termo em branco devolve a relação sem filtro (FILT-02). A extensão `unaccent` é habilitada por migração (T4).
- **Datas.** `Transaction.date_from_param("aaaa-mm-dd")` devolve `Date` ou `nil` quando inválido, como `month_from_param`. `occurred_from(date)` e `occurred_until(date)` são inclusivos.
- **Categoria pai.** `Category#self_and_subcategory_ids` devolve o próprio id e os das subcategorias. O controller resolve `Current.user.categories.find_by(id:)`; sem categoria do usuário, usa `[]` e a lista fica vazia (FILT-04).
- **Conta.** O controller resolve `Current.user.accounts.find_by(id:)`; sem conta do usuário, `account_id` vira `nil` mas o filtro continua ativo e a lista fica vazia. Para isso, `Transaction.filtered` recebe `account_ids:` (array) e `[]` filtra tudo; `nil` não filtra.
- **Por página.** `TransactionsController::PER_PAGE_OPTIONS = [10, 20, 50, 100]`; valor fora da lista usa 20 (`Kaminari default_per_page`). `.per(n)` encadeado ao `.page`.
- **Formulário.** Um `form_with ... method: :get` em `index.html.erb`, sem partial. Campos: `category_id`, `account_id`, `description`, `from`, `to`, `per_page`; `uncategorized` e `month` ativos vão como `hidden_field_tag`. Kaminari preserva a query nos links de página.
- **Ícone.** Desenhado à mão em SVG (`rect rx` `#047857` + "$" branco). PNG 512×512 e ICO 16/32/48 gerados com `convert` do host a partir do SVG.

---

## Test Coverage Matrix

> Gerado a partir do código, das guidelines e da spec; confirmar antes do Execute.
>
> Guidelines encontradas: `~/.claude/rules/cli.md`, `~/.claude/rules/principles.md`, skill `rails-dev` com exceções da memória (RSpec + FactoryBot, bigint + FK, services), `.specs/STATE.md` (AD-005, AD-006), `.specs/LESSONS.md`.
>
> Lições confirmadas aplicadas: L-005 (status exato de redirect), L-007 (ramo de falha com AC próprio), L-008 (dono testado com outros usuários), L-009 (textos exatos), L-010 (ordem por coluna de texto), L-017 (valor negativo).
>
> Piso: `spec/requests/transactions_spec.rb`, `spec/models/transaction_spec.rb`, `spec/requests/imports_spec.rb`, `spec/requests/layout_spec.rb`.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Model (scopes, helpers) | unit | Todo scope e ramo; 1:1 com os ACs de modelo; cada edge case listado | `spec/models/**/*_spec.rb` | `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec spec/models` |
| Controller / view | request | Toda rota tocada: caminho feliz, cada ramo de falha, isolamento com dois usuários, textos exatos | `spec/requests/**/*_spec.rb` | `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec spec/requests` |
| Migration / assets estáticos | none ou request | migração: build gate; arquivos de `public/`: request spec de `GET` | `spec/requests/**/*_spec.rb` | `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec` |

## Gate Check Commands

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | Tarefas só com testes de model | `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec spec/models` |
| Full | Tarefas com request spec | `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec` |
| Build | Fim de fase ou tarefa de migração | `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec` + `docker compose exec -T web bundle exec rubocop` + `docker compose exec -T web bin/brakeman --no-pager -q` |

---

## Execution Plan

### Phase 1: Aviso e ícone

Independentes das consultas.

```
T1 → T2 → T3
```

### Phase 2: Consultas

Base de modelo para os filtros.

```
T4 → T5 → T6
```

### Phase 3: Tela

T7 depende do T6 da fase 2.

```
T6 → T7 → T8
```

---

## Task Breakdown

### T1: Aviso de importação em segundo plano

**What**: `ImportsController#create` redireciona com notice "Importação recebida. Ela será processada em segundo plano." quando a importação é válida.
**Where**: `app/controllers/imports_controller.rb`
**Depends on**: None
**Reuses**: layout já renderiza `notice` (`app/views/layouts/application.html.erb`); `spec/requests/imports_spec.rb`
**Requirement**: IMPF-01

**Tools**:

- MCP: NONE
- Skill: `rails-dev`

**Done when**:

- [x] `POST /imports` válido responde 302 para `import_path(import)` com `flash[:notice]` igual ao texto exato, e a página seguinte o mostra.
- [x] `POST /imports` inválido responde 422 e a página não contém o aviso.
- [x] Gate check passes: `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec`
- [x] Test count: 481 → 483 exemplos, nenhum removido.

**Tests**: request
**Gate**: full

**Commit**: `feat(imports): announce background processing after upload`

---

### T2: Ícone novo e favicon.ico

**What**: Substituir `public/icon.svg` (quadrado arredondado `#047857` com "$" branco), regenerar `public/icon.png` 512×512 e criar `public/favicon.ico` 16/32/48.
**Where**: `public/icon.svg`
**Depends on**: T1
**Reuses**: `convert` do host (`/usr/bin/convert`); `public/icon.svg` e `public/icon.png` existentes são sobrescritos
**Requirement**: ICON-01

**Tools**:

- MCP: NONE
- Skill: NONE

**Done when**:

- [x] `public/icon.svg` contém `#047857` e não contém `red`; `public/icon.png` é PNG 512×512; `public/favicon.ico` é ICO com 16, 32 e 48 (conferir com `file` e `identify`).
- [x] Request spec: `GET /icon.svg` 200 com `#047857`; `GET /icon.png` 200 PNG 512×512; `GET /favicon.ico` 200 com content type de ícone.
- [x] Gate check passes: `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec`
- [x] Test count: 483 → 486 exemplos, nenhum removido.

**Tests**: request
**Gate**: full

**Commit**: `feat(layout): add app icon and favicon.ico`

---

### T3: Link do favicon no layout

**What**: Adicionar `<link rel="icon" href="/favicon.ico" sizes="any">` antes dos links de ícone existentes.
**Where**: `app/views/layouts/application.html.erb`
**Depends on**: T2
**Reuses**: `spec/requests/layout_spec.rb`
**Requirement**: ICON-02

**Tools**:

- MCP: NONE
- Skill: `rails-dev`

**Done when**:

- [x] O HTML do layout tem `link[rel=icon][href="/favicon.ico"][sizes=any]` e mantém os links de `icon.png`, `icon.svg` e `apple-touch-icon`.
- [x] Gate check passes: `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec`
- [x] Test count: 486 → 487 exemplos, nenhum removido.

**Tests**: request
**Gate**: full

**Commit**: `feat(layout): link favicon.ico in the layout head`

---

### T4: Habilitar a extensão unaccent

**What**: Migração `enable_extension "unaccent"`; `db/schema.rb` atualizado.
**Where**: `db/migrate/` (nova migração)
**Depends on**: None
**Reuses**: `bin/rails g migration`; padrão das migrações existentes em `db/migrate`
**Requirement**: FILT-02

**Tools**:

- MCP: NONE
- Skill: `rails-dev`

**Done when**:

- [x] `bin/rails db:migrate` no container web roda e `db/schema.rb` contém `enable_extension "unaccent"`.
- [x] `SELECT unaccent('café')` devolve `cafe` no banco de teste (conferido por `rails runner` com `RAILS_ENV=test`).
- [x] Gate check passes (Build): rspec + rubocop + brakeman.
- [x] Test count: 487 exemplos, 0 falhas.

**Tests**: none
**Gate**: build

**Commit**: `chore(db): enable the unaccent extension`

---

### T5: Categoria e subcategorias em uma lista de ids

**What**: `Category#self_and_subcategory_ids` devolve o id da categoria e os ids das subcategorias diretas.
**Where**: `app/models/category.rb`
**Depends on**: T4
**Reuses**: associação `subcategories`; `spec/models/category_spec.rb`
**Requirement**: FILT-04

**Tools**:

- MCP: NONE
- Skill: `rails-dev`

**Done when**:

- [x] Categoria pai com 2 subcategorias devolve 3 ids; subcategoria e pai sem filhos devolvem só o próprio id.
- [x] Gate check passes: `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec spec/models`
- [x] Test count: models 100 → 103 exemplos, nenhum removido.

**Tests**: unit
**Gate**: quick

**Commit**: `feat(categories): list a category and its subcategory ids`

---

### T6: Scopes de filtro em Transaction

**What**: Scopes `description_matching`, `in_accounts`, `occurred_from`, `occurred_until` e `in_categories`, o helper `date_from_param`, e `Transaction.filtered` estendido com `category_ids`, `account_ids`, `description`, `from` e `to`.
**Where**: `app/models/transaction.rb`
**Depends on**: T5
**Reuses**: `Transaction.filtered`, `month_from_param`, `in_category` (permanece para o relatório); `spec/models/transaction_spec.rb`
**Requirement**: FILT-02, FILT-03, FILT-04, FILT-05, FILT-06

**Tools**:

- MCP: NONE
- Skill: `rails-dev`

**Done when**:

- [x] Descrição: "uber" acha "UBER TRIP"; "cafe" acha "CAFÉ DA ESQUINA"; "café" acha "CAFE CENTRAL"; "50%" não acha "500 REAIS"; termo em branco e `nil` não filtram.
- [x] `in_accounts([])` devolve vazio e `filtered(account_ids: nil)` não filtra; `in_categories([])` devolve vazio.
- [x] `from`/`to` inclusivos, no mesmo dia, `from` > `to` vazio; `date_from_param` inválido devolve `nil`.
- [x] Combinação com `uncategorized`, `month` e a ordem `occurred_on desc, id desc` (empate por `id`).
- [x] Gate check passes: `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec spec/models`
- [x] Test count: models 103 → 119 exemplos, nenhum removido.

**Tests**: unit
**Gate**: quick

**Deviation**: `TransactionsController#index` passou `category_id:` a `Transaction.filtered`; o T6 troca esse keyword por `category_ids:`, então a chamada foi ajustada numa linha para manter a suíte verde. O T7 reescreve essa ação.

**Commit**: `feat(transactions): add description, account, category and date filters`

---

### T7: Filtros e por-página em TransactionsController#index

**What**: `index` lê `category_id`, `account_id`, `description`, `from`, `to`, `per_page`; resolve conta e categoria pelo usuário; aplica `Transaction.filtered` e `.per`; expõe `@accounts` e `@per_page`.
**Where**: `app/controllers/transactions_controller.rb`
**Depends on**: T6
**Reuses**: `Current.user.accounts.alphabetically`, `Category.grouped_for`, `Kaminari` (`.page`); `spec/requests/transactions_spec.rb`
**Requirement**: FILT-03, FILT-04, FILT-05, FILT-06, PAGE-01, PAGE-02

**Tools**:

- MCP: NONE
- Skill: `rails-dev`

**Done when**:

- [x] Cada filtro isolado e combinado devolve só as linhas esperadas (descrição, conta, categoria pai com subcategorias, subcategoria, `from`, `to`, `from` > `to`, data inválida ignorada, combinação com `uncategorized=1` e `month=`).
- [x] `account_id` e `category_id` de outro usuário ou inexistentes respondem 200 com lista vazia; com dois outros usuários antes e depois do usuário da sessão, nenhum filtro lista transação alheia.
- [x] `per_page` 10/20/50/100 limita as linhas; ausente, `7`, `abc` e `1000` usam 20.
- [x] Link de próxima página preserva `per_page` e filtros; `page` fora do alcance responde 200 com lista vazia.
- [x] Gate check passes: `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec`
- [x] Test count: 506 → 522 exemplos, nenhum removido.

**Tests**: request
**Gate**: full

**Commit**: `feat(transactions): filter by category, account, description and date with per-page`

---

### T8: Formulário de filtros e estado vazio na lista

**What**: Formulário `GET` acima da tabela com os campos e valores filtrados, link "Limpar filtros", seletor "Por página" e mensagem de estado vazio para filtros ativos.
**Where**: `app/views/transactions/index.html.erb`
**Depends on**: T7
**Reuses**: `button_classes`, `link_button_tag`, `empty_state_tag` (`app/helpers/components_helper.rb`); `Category#select_label`; `spec/requests/transactions_spec.rb`
**Requirement**: FILT-01, FILT-07, PAGE-01, PAGE-02

**Tools**:

- MCP: NONE
- Skill: `rails-dev`

**Done when**:

- [x] `/transactions` tem `form[method=get]` com campos "Categoria", "Conta", "Descrição", "De", "Até", "Por página", botão "Filtrar" e link "Limpar filtros".
- [x] "Por página" tem exatamente as opções 10, 20, 50 e 100; a opção atual vem selecionada (20 sem parâmetro).
- [x] Com filtros, selects, texto e datas voltam preenchidos; `uncategorized=1` e `month` vão em campos ocultos.
- [x] "Limpar filtros" aponta para `/transactions`, com `uncategorized=1` quando ativo.
- [x] Filtros ativos sem resultado mostram "Nenhuma transação encontrada para os filtros" com "Limpar filtros"; sem filtros e sem transações segue "Nenhuma transação encontrada"; a fila vazia segue "Tudo categorizado".
- [x] Gate check passes (Build): rspec + rubocop + brakeman.
- [x] Test count: 522 → 538 exemplos, nenhum removido.

**Tests**: request
**Gate**: build

**Deviation**: a view calcula `filtering` (algum de `category_id`, `account_id`, `description`, `from`, `to` preenchido) numa linha local, porque o controller do T7 não expõe esse dado e o T8 só toca `index.html.erb`.

**Commit**: `feat(transactions): add filter form and per-page selector to the list`

---

## Phase Execution Map

```
Phase 1 → Phase 2 → Phase 3

Phase 1:  T1 ------→ T2 ------→ T3
Phase 2:  T4 ------→ T5 ------→ T6
Phase 3:  T6 ------→ T7 ------→ T8
```

8 tarefas: cabem em um lote (≤ ~8), execução inline, sem sub-agentes. O Verifier roda sozinho depois do T8.

---

## Task Granularity Check

| Task | Scope | Status |
| ---- | ----- | ------ |
| T1: Aviso de importação | 1 ação de controller | ✅ Granular |
| T2: Ícone e favicon | 3 arquivos binários do mesmo desenho + spec | ⚠️ Coeso (um desenho, três formatos) |
| T3: Link no layout | 1 linha de view | ✅ Granular |
| T4: Migração `unaccent` | 1 migração | ✅ Granular |
| T5: ids de categoria | 1 método | ✅ Granular |
| T6: scopes de filtro | 1 arquivo, scopes coesos | ⚠️ Coeso |
| T7: controller | 1 ação | ✅ Granular |
| T8: view da lista | 1 arquivo | ✅ Granular |

## Diagram-Definition Cross-Check

| Task | Depends On (task body) | Diagram Shows | Status |
| ---- | ---------------------- | ------------- | ------ |
| T1 | None | início da fase 1 | ✅ Match |
| T2 | T1 | T1 → T2 | ✅ Match |
| T3 | T2 | T2 → T3 | ✅ Match |
| T4 | None | início da fase 2 | ✅ Match |
| T5 | T4 | T4 → T5 | ✅ Match |
| T6 | T5 | T5 → T6 | ✅ Match |
| T7 | T6 | T6 → T7 (fase anterior) | ✅ Match |
| T8 | T7 | T7 → T8 | ✅ Match |

## Test Co-location Validation

| Task | Code Layer Created/Modified | Matrix Requires | Task Says | Status |
| ---- | --------------------------- | --------------- | --------- | ------ |
| T1 | Controller | request | request | ✅ OK |
| T2 | Assets estáticos | none ou request | request | ✅ OK |
| T3 | View (layout) | request | request | ✅ OK |
| T4 | Migration | none | none | ✅ OK |
| T5 | Model | unit | unit | ✅ OK |
| T6 | Model | unit | unit | ✅ OK |
| T7 | Controller | request | request | ✅ OK |
| T8 | View | request | request | ✅ OK |

## Requirement Coverage

| Requirement | Tarefas |
| ----------- | ------- |
| FILT-01 | T8 |
| FILT-02 | T4, T6 |
| FILT-03 | T6, T7 |
| FILT-04 | T5, T6, T7 |
| FILT-05 | T6, T7 |
| FILT-06 | T6, T7 |
| FILT-07 | T8 |
| PAGE-01 | T7, T8 |
| PAGE-02 | T7, T8 |
| IMPF-01 | T1 |
| ICON-01 | T2 |
| ICON-02 | T3 |

**Coverage:** 12 total, 12 mapped to tasks, 0 unmapped ✅
