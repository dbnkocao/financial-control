# Categories Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/categories/spec.md`
**Design**: não há arquivo próprio. O schema está em `.design/controle-de-gastos.md` › Category, e as decisões abaixo ficam nas tarefas.
**Status**: Draft

### Decisões desta slice

- **Cadastro com padrões por service explícito.** O cadastro não usa callback, conforme `principles.md` e AD-006.
  - `DefaultCategories` cria as 13 categorias e as 4 regras padrão de um usuário.
  - `UserRegistration` recebe o `defaults` pelo construtor e grava o `User` e os padrões numa só transação.
  - O `RegistrationsController#create` passa a chamar `UserRegistration`.
- **`category_rules` nasce completa nesta slice.** São `user_id` (FK), `category_id` (FK) e `pattern` not null, sem `strip`, com índice único em `(user_id, lower(pattern))`. A validação de unicidade e a interface de regras vêm na slice categorization.
- **CAT-09 fica para a slice imports.** A tabela `transactions` ainda não existe. Descategorizar precisa anular `category_id` **e** `category_source`, e o `dependent: :nullify` anula só o primeiro. Por isso a slice imports implementa e testa esse passo de forma explícita.
- **Apagar redireciona com 303**, não com 302, pelo mesmo critério de AUTH-08 e ACCT-10. O AC da spec é corrigido no T7.

---

## Test Coverage Matrix

> Gerado a partir do código, das guidelines e da spec; confirmar antes do Execute.
>
> Guidelines encontradas:
> - `~/.claude/rules/cli.md`
> - `~/.claude/rules/principles.md`: services, DI pelo construtor, sem side effect em callback.
> - skill `rails-dev`, com as exceções da memória: RSpec + FactoryBot, bigint + FK e services.
> - `.specs/STATE.md`: AD-005, AD-006, AD-009 e AD-010.
>
> O piso vem dos testes existentes:
> - `spec/models/account_spec.rb`
> - `spec/requests/accounts_spec.rb`
> - `spec/requests/account_pages_spec.rb`
>
> Lições candidatas aplicadas:
> - L-008: o dono é testado com o usuário da sessão entre outros dois.
> - L-011: os componentes são conferidos pelo marcador ou pela classe exata.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Model (validações, normalização, enum, scopes, associações dependentes) | unit | Toda validação, scope e `dependent`; 1:1 com os ACs de modelo; todo edge case listado | `spec/models/**/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/models` |
| Service | unit | Todos os ramos, incluindo a falha com rollback; 1:1 com os ACs de regra de negócio | `spec/services/**/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/services` |
| Controller / rota / view | integration (request spec) | Toda rota da tarefa: caminho feliz, edge cases e erros (422, 404 de outro usuário, redirect sem sessão); status e textos da spec; componentes conferidos por marcador ou classe exata | `spec/requests/**/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/requests` |
| Migration / seeds | none | - (build gate only) | - | build gate only |

## Gate Check Commands

> Gerado a partir de `~/.claude/rules/cli.md` e AD-009; confirmar antes do Execute. Tudo roda no container `web`.

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | After tasks with unit tests only | `docker compose run --rm web bundle exec rspec spec/models spec/services spec/jobs spec/helpers` |
| Full | After tasks with integration/e2e tests | `docker compose run --rm web bundle exec rspec` |
| Build | After phase completion or config-only tasks | `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"` |

---

## Execution Plan

Phases are ordered and run sequentially - each phase completes before the next begins, and tasks within a phase execute in order.

### Phase 1: Models

```
T1 → T2
```

### Phase 2: Padrões no cadastro

```
T3 → T4
```

### Phase 3: CRUD `/categories`

```
T5 → T6 → T7
```

---

## Task Breakdown

### T1: Tabela `categories` e model `Category`

**What**: Tabela e model da categoria.
- Migration `categories`: `user_id` (bigint, FK, not null), `name` (not null) e `kind` (string, not null), com índice único em `(user_id, lower(name))`.
- Model `Category`:
  - `belongs_to :user`;
  - `enum :kind` (`expense`, `transfer`, `income`, `validate: true`);
  - nome obrigatório e único por usuário, sem diferenciar maiúsculas;
  - `normalizes :name` com `strip`;
  - scope `ordered`, que agrupa por `kind` na ordem expense → transfer → income e depois ordena por nome;
  - `kind_label` e `kind_options`, com os rótulos em `pt-BR.yml`: "Despesa", "Transferência", "Receita".
- `User has_many :categories, dependent: :destroy`.
- Factory `:category`.

**Where**: `app/models/category.rb`
**Depends on**: None
**Reuses**: padrão de `Account` (`app/models/account.rb`: `normalizes`, rótulos via `I18n`, índice por `lower(name)`)
**Requirement**: CAT-06, CAT-07, CAT-12

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Model spec: "Mercado" e "mercado" no mesmo usuário → inválido em `name`; o mesmo nome em outro usuário é válido (CAT-06)
- [x] Model spec: `name` vazio → inválido em `name`; `kind` "poupanca" → inválido em `kind` (CAT-07)
- [x] Model spec: " Mercado " é gravado como "Mercado" (Assumption "Unicidade do nome")
- [x] Model spec: `ordered` devolve expense por nome, depois transfer, depois income (CAT-12, parte de modelo)
- [x] Model spec: o rótulo de cada `kind` é "Despesa", "Transferência" e "Receita"
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/models spec/services spec/jobs spec/helpers`
- [x] Test count: 5+ exemplos novos, nenhum removido

**Tests**: unit
**Gate**: quick

**Commit**: `feat(categories): category model with kind and unique name`

---

### T2: Tabela `category_rules` e model `CategoryRule`

**What**: Tabela e model das regras de categorização.
- Migration `category_rules`: `user_id` (FK, not null), `category_id` (FK, not null) e `pattern` (not null), com índice único em `(user_id, lower(pattern))`.
- Model `CategoryRule`: `belongs_to :user`, `belongs_to :category` e `validates :pattern, presence: true`. O `pattern` não passa por `strip`.
- `Category has_many :category_rules, dependent: :destroy` e `User has_many :category_rules`.
- Factory `:category_rule`.

**Where**: `app/models/category_rule.rb`
**Depends on**: T1
**Reuses**: `Category` do T1
**Requirement**: CAT-10 (parte de modelo)

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Model spec: apagar uma categoria apaga as regras dela e mantém as regras de outra categoria (CAT-10)
- [x] Model spec: `pattern` "Pagamento em " é gravado com o espaço final (Assumption "Regras padrão")
- [x] Gate check passes: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"` (fim da Phase 1)
- [x] Test count: 2+ exemplos novos, nenhum removido

**Tests**: unit
**Gate**: build

**Commit**: `feat(categories): category rule model`

---

### T3: Service `DefaultCategories`

**What**: `DefaultCategories#create_for(user)` cria para o usuário as 13 categorias da lista padrão e as 4 `CategoryRule` padrão, todas apontando para a Transferência dele. Nesta tarefa, `db/seeds.rb` passa a criar os padrões do usuário demo quando ele ainda não tem categorias.

**Where**: `app/services/default_categories.rb`
**Depends on**: None (Phase 1 completa)
**Reuses**: `Category` e `CategoryRule` (T1 e T2)
**Requirement**: CAT-01, CAT-02, CAT-04

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Service spec: o usuário fica com exatamente as 13 categorias da lista, com os `kind` indicados (CAT-01)
- [x] Service spec: o usuário fica com as 4 regras exatas, incluindo "Pagamento em " com o espaço final, todas com a categoria Transferência dele (CAT-02)
- [x] Service spec: com outro usuário já com padrões, as categorias e regras dele não mudam (CAT-04)
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/models spec/services spec/jobs spec/helpers`
- [x] Test count: 3+ exemplos novos, nenhum removido

**Tests**: unit
**Gate**: quick

**Commit**: `feat(categories): default categories and rules service`

---

### T4: Cadastro cria os padrões na mesma transação

**What**: Service `UserRegistration.new(user, defaults: DefaultCategories.new)`.
- `#save` grava o `User` e chama `defaults.create_for(user)` dentro de `ActiveRecord::Base.transaction`.
- Retorna `false` com os erros no `user` quando a validação falha.
- Levanta a exceção e desfaz tudo quando os padrões falham.
- `RegistrationsController#create` passa a usar `UserRegistration`.

**Where**: `app/services/user_registration.rb`
**Depends on**: T3
**Reuses**: `DefaultCategories` (T3); `RegistrationsController` (`app/controllers/registrations_controller.rb`)
**Requirement**: CAT-01, CAT-02, CAT-03

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Service spec: com um `defaults` que levanta erro, `User.count`, `Category.count` e `CategoryRule.count` não mudam (CAT-03)
- [x] Service spec: com um usuário inválido, `#save` retorna `false` e nada é gravado
- [x] Request spec: `POST /registration` válido deixa o novo usuário com 13 categorias e 4 regras (CAT-01, CAT-02 de ponta a ponta)
- [x] Os specs de cadastro existentes (`spec/requests/registrations_spec.rb`) passam sem mudança
- [x] Gate check passes: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"` (fim da Phase 2)
- [x] Test count: 3+ exemplos novos, nenhum removido

**Tests**: integration
**Gate**: build

**Commit**: `feat(categories): create defaults with the user in one transaction`

---

### T5: Listar e cadastrar categorias

**What**:
- `resources :categories, only: %i[ index new create ]`.
- `CategoriesController#index`, `#new` e `#create`, sempre via `Current.user.categories`.
- Views:
  - `index` com `table_tag` (nome, tipo, ações) e `empty_state_tag` para quando não houver categorias;
  - `new` com `_form`, usando `field_tag` para o nome e para o `kind`, com os rótulos em português.
- Link "Categorias" no `nav`, com `nav_link_tag ... section: :categories`.
- O `create` redireciona (302) para `/categories` com aviso.

**Where**: `app/controllers/categories_controller.rb`
**Depends on**: None (Phase 2 completa)
**Reuses**: `ComponentsHelper`; `nav_link_tag`; `AccountsController` como padrão; `sign_in_as`
**Requirement**: CAT-05, CAT-06, CAT-07, CAT-12

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Request spec: `POST /categories` válido grava a categoria do usuário da sessão, que fica entre outros dois usuários, e redireciona 302 para `/categories` (CAT-05)
- [x] Request spec: nome repetido ("mercado" com "Mercado" existente) → 422, `#name_error`, nada gravado (CAT-06)
- [x] Request spec: nome vazio → 422 com `#name_error`; `kind` inválido → 422 com `#kind_error`; nada gravado (CAT-07)
- [x] Request spec: `/categories` lista só as categorias do usuário, na ordem de `ordered` e com o rótulo do `kind`; a de outro usuário não aparece (CAT-12)
- [x] Request spec: sem sessão, `GET /categories` → 302 para `/session/new`
- [x] Request spec: em `/categories`, o `nav` tem o link "Categorias" com `aria-current="page"`
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec`
- [x] Test count: 6+ exemplos novos, nenhum removido

**Tests**: integration
**Gate**: full

**Commit**: `feat(categories): list and create categories`

---

### T6: Editar categoria

**What**: `CategoriesController#edit` e `#update` via `Current.user.categories.find`.
- Nome e `kind` são editáveis.
- Se salvar, redireciona (302) para `/categories` com aviso.
- Se não salvar, responde 422.

**Where**: `app/controllers/categories_controller.rb` (modify)
**Depends on**: T5
**Reuses**: `_form` do T5
**Requirement**: CAT-08, CAT-11

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Request spec: `PATCH /categories/:id` com nome e `kind` novos grava os dois e redireciona 302 para `/categories` (CAT-08)
- [x] Request spec: `PATCH` com nome vazio → 422 e categoria inalterada
- [x] Request spec: `edit` e `update` com `:id` de outro usuário → 404, categoria inalterada (CAT-11)
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec`
- [x] Test count: 4+ exemplos novos, nenhum removido

**Tests**: integration
**Gate**: full

**Commit**: `feat(categories): edit category name and kind`

---

### T7: Apagar categoria

**What**: `CategoriesController#destroy` via `Current.user.categories.find`.
- Apaga a categoria e as regras dela.
- Redireciona (303) para `/categories` com aviso.
- Na lista, "Apagar" é `action_button_tag` com a confirmação "Apagar a categoria <nome>? As transações dela voltam para Sem categoria.".
- Nesta tarefa, a spec muda o AC 6 de 302 para 303 e registra a mudança nas Assumptions.

**Where**: `app/controllers/categories_controller.rb` (modify)
**Depends on**: T6
**Reuses**: `action_button_tag`; o padrão do destroy de `AccountsController`
**Requirement**: CAT-10, CAT-11 (CAT-09 fica para a slice imports)

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Request spec: `DELETE /categories/:id` apaga a categoria e as regras dela e redireciona 303 para `/categories` (CAT-10)
- [x] Request spec: apagar Transferência apaga as 4 regras padrão (edge case)
- [x] Request spec: a lista tem o botão "Apagar" com `button_classes(:danger)` e a confirmação da spec
- [x] Request spec: `DELETE` com `:id` de outro usuário → 404, categoria e regras continuam (CAT-11)
- [x] Gate check passes: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"` (fim da Phase 3)
- [x] Test count: 4+ exemplos novos, nenhum removido

**Tests**: integration
**Gate**: build

**Commit**: `feat(categories): delete category with its rules`

---

## Phase Execution Map

```
Phase 1 → Phase 2 → Phase 3

Phase 1:  T1 → T2
Phase 2:  T3 → T4
Phase 3:  T5 → T6 → T7
```

São 7 tarefas, que cabem num lote só, então a execução é inline. Depois do T7, o Verifier roda.

---

## Task Granularity Check

| Task | Scope | Status |
| ---- | ----- | ------ |
| T1: `Category` | 1 model + a migration dele + locale | ✅ Granular |
| T2: `CategoryRule` | 1 model + a migration dele | ✅ Granular |
| T3: `DefaultCategories` | 1 service (+ seeds do usuário demo) | ✅ Granular |
| T4: `UserRegistration` | 1 service + troca de 1 chamada no controller | ✅ Granular |
| T5: index/new/create | 1 controller com 3 ações + views + rota + link no `nav` | ⚠️ Mesmo padrão do T2 de accounts |
| T6: edit/update | 2 ações no mesmo controller | ✅ Granular |
| T7: destroy | 1 ação + botão na lista | ✅ Granular |

## Diagram-Definition Cross-Check

| Task | Depends On (task body) | Diagram Shows | Status |
| ---- | ---------------------- | ------------- | ------ |
| T1 | None | início da Phase 1 | ✅ Match |
| T2 | T1 | T1 → T2 | ✅ Match |
| T3 | None (Phase 1 completa) | início da Phase 2 | ✅ Match |
| T4 | T3 | T3 → T4 | ✅ Match |
| T5 | None (Phase 2 completa) | início da Phase 3 | ✅ Match |
| T6 | T5 | T5 → T6 | ✅ Match |
| T7 | T6 | T6 → T7 | ✅ Match |

## Test Co-location Validation

| Task | Code Layer Created/Modified | Matrix Requires | Task Says | Status |
| ---- | --------------------------- | --------------- | --------- | ------ |
| T1 | Model + migration | unit | unit | ✅ OK |
| T2 | Model + migration | unit | unit | ✅ OK |
| T3 | Service (+ seeds) | unit | unit | ✅ OK |
| T4 | Service + controller | integration | integration | ✅ OK |
| T5 | Controller + view + rota | integration | integration | ✅ OK |
| T6 | Controller + view | integration | integration | ✅ OK |
| T7 | Controller + view | integration | integration | ✅ OK |
