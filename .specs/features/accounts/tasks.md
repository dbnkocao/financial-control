# Accounts Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/accounts/spec.md`
**Design**: none. É um CRUD convencional (`resources :accounts`), com o schema definido em `.design/controle-de-gastos.md` › Account.
**Status**: Draft

---

## Test Coverage Matrix

> Gerado a partir do código e das guidelines; confirmar antes do Execute.
>
> Guidelines encontradas:
> - `~/.claude/rules/cli.md`: comandos RSpec, RuboCop e Brakeman.
> - `~/.claude/rules/principles.md`: SRP, services, sem side effect em callback.
> - skill `rails-dev`: CRUD, `only:`, lookup escopado em `Current.user`, views que não consultam.
> - `.specs/STATE.md` AD-005/AD-007/AD-009.
>
> O piso vem dos testes existentes da slice authentication: `spec/models/user_spec.rb` e `spec/requests/*_spec.rb`, com FactoryBot e `sign_in_as`.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Model (validações, normalização, enum, rótulos) | unit | Toda validação e normalização; 1:1 com os ACs de validação; todo edge case listado | `spec/models/**/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/models` |
| Controller / rota / view | integration (request spec) | Toda rota da tarefa: caminho feliz, todo edge case e todo erro (422, 404 de outro usuário, redirect sem sessão); status e textos da spec | `spec/requests/**/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/requests` |
| Migration / schema | none | - (build gate only) | - | build gate only |

## Gate Check Commands

> Gerado a partir de `~/.claude/rules/cli.md` e AD-009; confirmar antes do Execute. Tudo roda no container `web`.

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | After tasks with unit tests only | `docker compose run --rm web bundle exec rspec spec/models spec/services spec/jobs` |
| Full | After tasks with integration/e2e tests | `docker compose run --rm web bundle exec rspec` |
| Build | After phase completion or config-only tasks | `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"` |

---

## Execution Plan

Phases are ordered and run sequentially - each phase completes before the next begins, and tasks within a phase execute in order.

### Phase 1: Model

Tabela `accounts` e model `Account` com as regras de nome e `kind`.

```
T1
```

### Phase 2: CRUD

Rotas e `AccountsController`, um grupo de ações por tarefa.

```
T2 → T3 → T4
```

---

## Task Breakdown

### T1: Tabela `accounts` e model `Account`

**What**: Migration e model da conta.

Migration:
- `accounts` com `user_id` (bigint, FK, not null), `name` (not null) e `kind` (string, not null).
- Índice único em `(user_id, lower(name))`.

Model:
- `Account` com `belongs_to :user` e `enum :kind` em string (`nubank_checking`, `nubank_card`, `xp_card`, `validate: true`).
- `normalizes :name` com `strip`.
- Nome obrigatório e único por usuário, sem diferenciar maiúsculas.
- `attr_readonly :kind`.
- `User has_many :accounts`.
- Rótulos de `kind` e nomes de atributo em `config/locales/pt-BR.yml`: "Conta Nubank", "Cartão Nubank", "Cartão XP".
- Factory `:account`.

**Where**: `app/models/account.rb`
**Depends on**: None
**Reuses**: padrão de `User` (`normalizes`, mensagens via `pt-BR.yml`); factory `:user`
**Requirement**: ACCT-03, ACCT-04, ACCT-05, ACCT-08, ACCT-12

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Model spec: nome repetido no mesmo usuário ("Nubank" x "nubank") é inválido com erro em `name` (ACCT-03)
- [x] Model spec: mesmo nome em outro usuário é válido (ACCT-04)
- [x] Model spec: `name` vazio é inválido em `name`; `kind` "itau" é inválido em `kind` (ACCT-05)
- [x] Model spec: `update(kind: "xp_card")` numa conta `nubank_checking` levanta `ActiveRecord::ReadonlyAttributeError` e o banco mantém `nubank_checking` (ACCT-08; `load_defaults 8.1` liga `raise_on_assign_to_attr_readonly`)
- [x] Model spec: " Nubank " é gravado como "Nubank" e colide com "nubank" (ACCT-12)
- [x] Model spec: o rótulo de cada `kind` é o da spec (Assumption "Rótulos de `kind`")
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/models spec/services spec/jobs`
- [x] Test count: 6+ exemplos novos passam, nenhum removido

**Tests**: unit
**Gate**: quick

**Commit**: `feat(accounts): account model with unique name and fixed kind`

---

### T2: Listar e cadastrar contas

**What**: Rotas, controller e views de listagem e cadastro.
- `resources :accounts, only: %i[ index new create ]`; `edit`, `update` e `destroy` entram na rota junto com as ações, no T3 e no T4.
- `AccountsController#index`, `#new` e `#create`, sempre via `Current.user.accounts`.
- Views `index` e `new` com `_form`: lista por nome com o rótulo do `kind`; estado vazio com "Nova conta"; `select` de `kind` com os rótulos; erros por campo com `field_error`.
- `create` redireciona (302) para `/accounts` com aviso.
- `RegistrationsController` e o spec de cadastro passam a usar `new_account_path` no lugar da string `"/accounts/new"`.

**Where**: `app/controllers/accounts_controller.rb`
**Depends on**: None (Phase 1 completa)
**Reuses**: `Account` do T1; helper `field_error` (`app/helpers/application_helper.rb`); `sign_in_as` (`spec/support/authentication_helpers.rb`)
**Requirement**: ACCT-01, ACCT-02, ACCT-03, ACCT-05, ACCT-06

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Request spec: sem contas, `GET /accounts` mostra o link "Nova conta" para `/accounts/new` (ACCT-01)
- [x] Request spec: `POST /accounts` válido grava a conta do usuário da sessão e redireciona 302 para `/accounts` (ACCT-02)
- [x] Request spec: nome repetido → 422, erro no campo nome, `Account.count` inalterado (ACCT-03)
- [x] Request spec: nome vazio → 422 com erro no nome; `kind` fora do enum → 422 com erro no kind; nenhuma gravação (ACCT-05)
- [x] Request spec: `GET /accounts` lista só as contas do usuário, em ordem de nome, com o rótulo do `kind`; a conta de outro usuário não aparece (ACCT-06)
- [x] Request spec: `GET /accounts` sem sessão → 302 `/session/new` (AD-005; repete AUTH-09 numa rota protegida real)
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec`
- [x] Test count: 6+ exemplos novos passam, nenhum removido

**Tests**: integration
**Gate**: full

**Commit**: `feat(accounts): list and create accounts`

---

### T3: Editar conta

**What**: `AccountsController#edit` e `#update`, com a busca por `Current.user.accounts.find`.
- O formulário de edição não mostra `kind`.
- `update` só permite `name`.
- Se salvar, redireciona (302) para `/accounts` com aviso.
- Se não salvar, responde 422.

**Where**: `app/controllers/accounts_controller.rb` (modify)
**Depends on**: T2
**Reuses**: `_form` do T2
**Requirement**: ACCT-07, ACCT-08, ACCT-09, ACCT-11

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Request spec: `PATCH /accounts/:id` com nome novo grava e redireciona 302 para `/accounts` (ACCT-07)
- [x] Request spec: `PATCH` com `kind: "xp_card"` mantém o `kind` original (ACCT-08)
- [x] Request spec: `GET /accounts/:id/edit` não tem campo `account[kind]` (ACCT-09)
- [x] Request spec: `edit` e `update` com `:id` de outro usuário → 404, conta inalterada (ACCT-11)
- [x] Request spec: `PATCH` com nome vazio → 422 (erro de edição)
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec`
- [x] Test count: 5+ exemplos novos passam, nenhum removido

**Tests**: integration
**Gate**: full

**Commit**: `feat(accounts): rename account`

---

### T4: Apagar conta

**What**: `AccountsController#destroy` via `Current.user.accounts.find`.
- Na lista, cada conta tem o botão "Apagar" com `data-turbo-confirm` "Apagar a conta <nome> e todas as transações dela?".
- Depois de apagar, redireciona (303) para `/accounts` com aviso.
- O apagar em cascata de `Import`/`Transaction` é declarado na slice imports, quando as associações existirem (Assumption da spec).

**Where**: `app/controllers/accounts_controller.rb` (modify)
**Depends on**: T3
**Reuses**: lista do T2
**Requirement**: ACCT-10, ACCT-11

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Request spec: `DELETE /accounts/:id` apaga a conta e redireciona 303 para `/accounts` (ACCT-10, parte desta slice)
- [x] Request spec: a lista mostra o botão de apagar com o texto de confirmação da spec (Assumption "Confirmação antes de apagar")
- [x] Request spec: `DELETE` com `:id` de outro usuário → 404, conta continua gravada (ACCT-11)
- [x] Gate check passes: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"` (fim da Phase 2)
- [x] Test count: 3+ exemplos novos passam, nenhum removido

**Tests**: integration
**Gate**: build

**Commit**: `feat(accounts): delete account`

---

## Phase Execution Map

```
Phase 1 → Phase 2

Phase 1:  T1
Phase 2:  T2 → T3 → T4
```

Execução sequencial de T1 a T4. As 4 tarefas cabem num lote só, então a execução é inline, sem subagentes.

---

## Task Granularity Check

| Task | Scope | Status |
| ---- | ----- | ------ |
| T1: model `Account` | 1 model + a migration dele + locale | ✅ Granular (coeso) |
| T2: index/new/create | 1 controller com 3 ações ligadas + views + rota | ⚠️ Rota e views vão junto com as ações; a troca de `"/accounts/new"` em `RegistrationsController` é de 1 linha |
| T3: edit/update | 2 ações no mesmo controller | ✅ Granular |
| T4: destroy | 1 ação + botão na lista | ✅ Granular |

## Diagram-Definition Cross-Check

| Task | Depends On (task body) | Diagram Shows | Status |
| ---- | ---------------------- | ------------- | ------ |
| T1 | None | início da Phase 1 | ✅ Match |
| T2 | None (Phase 1 completa) | início da Phase 2 | ✅ Match |
| T3 | T2 | T2 → T3 | ✅ Match |
| T4 | T3 | T3 → T4 | ✅ Match |

## Test Co-location Validation

| Task | Code Layer Created/Modified | Matrix Requires | Task Says | Status |
| ---- | --------------------------- | --------------- | --------- | ------ |
| T1 | Model + migration | unit | unit | ✅ OK |
| T2 | Controller + view + rota | integration | integration | ✅ OK |
| T3 | Controller + view | integration | integration | ✅ OK |
| T4 | Controller + view | integration | integration | ✅ OK |
