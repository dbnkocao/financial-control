# Notifications Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/notifications/spec.md`
**Design**: inline (plano aprovado por Daniel em 2026-11-15; sem `design.md`)
**Status**: In progress

---

## Test Coverage Matrix

> Guidelines: `~/.claude/rules/cli.md`, `~/.claude/rules/principles.md`, skill `rails-dev` com as exceções da memória (RSpec + FactoryBot, bigint + FK, services), `.specs/STATE.md` AD-005, AD-009, AD-015, lições L-005, L-007, L-008.
> Piso: `spec/services/imports/process_spec.rb`, `spec/requests/imports_spec.rb`, `spec/requests/layout_spec.rb`.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Model (`Notification`, `User`, `Import`) | unit | associações, `dependent`, unicidade, scopes, `read` | `spec/models/**/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/models` |
| Service (`ImportNotification`, `Imports::Process`) | unit (com banco) | 1:1 com NOTIF-01..04; payload do broadcast (alvo, stream, badge) | `spec/services/**/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/services` |
| Controller / rota / view | integration (request spec) | caminho feliz com 303, 404 de outro usuário, visitante, idempotência; header com badge e itens (L-008) | `spec/requests/**/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/requests` |
| Browser | e2e (Playwright) | badge ao vivo via Action Cable; clicar → importação, badge some | `e2e/playwright/e2e/*.spec.ts` | `cd e2e && npx playwright test notifications` |
| Config (`cable.yml`, `database.yml`) | unit | adapter de development | `spec/initializers/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/initializers` |
| Migration | none | - (build gate only) | - | build gate only |

## Gate Check Commands

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | After tasks with unit tests only | `docker compose run --rm web bundle exec rspec spec/models spec/services spec/initializers spec/jobs` |
| Full | After tasks with integration/e2e tests | `docker compose run --rm web bundle exec rspec` |
| Build | After phase completion or config-only tasks | `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"` |

---

## Execution Plan

### Phase 1: Sino de notificação

```
T1 → T2 → T3 → T4 → T5 → T6
```

---

## Task Breakdown

### T1: Action Cable em `solid_cable` no development

**What**: `config/cable.yml` development com `adapter: solid_cable` e `connects_to: { database: { writing: :cable } }`; `config/database.yml` development ganha `cable:` (`financial_control_development_cable`, `migrations_paths: db/cable_migrate`); spec que lê o `cable.yml` de development.
**Where**: `config/cable.yml`
**Depends on**: None
**Reuses**: bloco `production` do `cable.yml`, bloco `queue` de development no `database.yml`
**Requirement**: NOTIF-14

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Spec: o `cable.yml` de development tem `adapter: solid_cable` e escreve no banco `cable`
- [x] `bin/rails db:prepare` cria `financial_control_development_cable`
- [x] Gate check passes: build

**Tests**: unit
**Gate**: build

**Commit**: `build(cable): use solid_cable in development`

---

### T2: Tabela e modelo `Notification`

**What**: migração `create_notifications` (`user_id` e `import_id` bigint com FK `on_delete: :cascade`, índice único em `import_id`, `read_at`, índice `[user_id, read_at]`); `Notification` com `belongs_to :user, :import`, scopes `unread` e `recent`, `read`; `User has_many :notifications, dependent: :delete_all`; `Import has_one :notification, dependent: :delete`; factory `:notification`.
**Where**: `app/models/notification.rb`
**Depends on**: T1
**Reuses**: `spec/factories/imports.rb`
**Requirement**: NOTIF-03, NOTIF-12, NOTIF-13

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Model spec: segunda notificação para o mesmo import → `ActiveRecord::RecordNotUnique` (NOTIF-03)
- [x] Model spec: apagar o import apaga a notificação (NOTIF-12); apagar o usuário apaga as dele (NOTIF-13)
- [x] Model spec: `unread` só traz `read_at` nulo; `recent` traz 10, mais nova primeiro; `read` grava `read_at` uma vez
- [x] Gate check passes: quick

**Tests**: unit
**Gate**: quick

**Commit**: `feat(notifications): add notification model`

---

### T3: `ImportNotification` e o partial do sino

**What**: `ImportNotification#call` cria a notificação (`create_or_find_by!`) e faz `broadcast_replace_to [user, :notifications]` do partial `notifications/_bell` com `Notification.bell_locals(user)`; partial do sino (botão "Notificações", badge `data-notification-count`, dropdown com `disclosure`, itens `button_to`, "Nenhuma notificação"); ícone `bell` em `components/_icon`; `Notification#title`; a rota `notification_reading` (o partial precisa dela para renderizar; o controller fica em T5).
**Where**: `app/services/import_notification.rb`
**Depends on**: T2
**Reuses**: `Imports::Process#broadcast`, `app/javascript/controllers/disclosure_controller.js`, `icon_tag`
**Requirement**: NOTIF-04

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Service spec: cria a notificação não lida do dono
- [x] Service spec: chamado duas vezes, mantém uma notificação
- [x] Service spec: broadcast `replace` com alvo `notification_bell` no stream `[user, :notifications]` e `data-notification-count` igual às não lidas (NOTIF-04)
- [x] Gate check passes: quick

**Tests**: unit
**Gate**: quick

**Commit**: `feat(notifications): notify and broadcast the bell for a finished import`

---

### T4: Notificar ao terminar o `Imports::Process`

**What**: colaborador injetável `notification:` em `Imports::Process`; no fim de `call`, notifica quando o import terminou (`deletable?`).
**Where**: `app/services/imports/process.rb`
**Depends on**: T3
**Reuses**: injeção de `importer:`/`matcher:`/`generation:`
**Requirement**: NOTIF-01, NOTIF-02

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [ ] Service spec: import `completed` → uma notificação não lida do dono, ligada ao import (NOTIF-01)
- [ ] Service spec: import `failed` (arquivo não reconhecido e falha da geração por IA) → uma notificação não lida (NOTIF-02)
- [ ] Service spec: enquanto o importador lê o arquivo, não há notificação
- [ ] Gate check passes: build (fim da fase)

**Tests**: unit
**Gate**: build

**Commit**: `feat(imports): notify the owner when an import finishes`

---

### T5: Sino no header e `Notifications::ReadingsController`

**What**: layout com `turbo_stream_from Current.user, :notifications` e o partial do sino antes de "Sair"; rota `resources :notifications, only: [] { resource :reading, only: :create }`; `Notifications::ReadingsController#create` busca em `Current.user.notifications`, chama `read` (só se não lida) e redireciona para a importação com 303.
**Where**: `app/controllers/notifications/readings_controller.rb`
**Depends on**: T4
**Reuses**: `spec/requests/layout_spec.rb`, `sign_in_as`
**Requirement**: NOTIF-05, NOTIF-06, NOTIF-07, NOTIF-08, NOTIF-09, NOTIF-10, NOTIF-11

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [ ] Request spec: badge com o número de não lidas; sem badge com 0 (NOTIF-05), com notificação de outro usuário presente (L-008)
- [ ] Request spec: itens com o texto exato e a data; 10 no máximo; "Nenhuma notificação" (NOTIF-06)
- [ ] Request spec: a página assina o stream `[user, :notifications]` (NOTIF-07)
- [ ] Request spec: POST da própria → `read_at` gravado, 303 para `/imports/:id` (NOTIF-08)
- [ ] Request spec: de outro usuário → 404, `read_at` nulo (NOTIF-09); visitante → `/session/new` (NOTIF-10); já lida → `read_at` mantido, 303 (NOTIF-11)
- [ ] Gate check passes: full

**Tests**: integration
**Gate**: full

**Commit**: `feat(notifications): show the bell in the header and mark a notification as read`

---

### T6: Jornada Playwright do sino

**What**: `e2e/playwright/e2e/notifications.spec.ts` e o scenario `e2e/app_commands/scenarios/notifications/pending_import.rb` + comando `process_import`: página aberta, processa o import no servidor, badge "1" aparece sem recarregar; clicar no item abre a importação e o badge some.
**Where**: `e2e/playwright/e2e/notifications.spec.ts`
**Depends on**: T5
**Reuses**: `e2e/playwright/support`, `e2e/app_commands/scenarios/imports`
**Requirement**: NOTIF-04, NOTIF-05, NOTIF-08

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [ ] E2E: badge aparece ao vivo depois do processamento
- [ ] E2E: clicar → URL da importação, sem badge
- [ ] Gate check passes: build + suíte Playwright

**Tests**: e2e
**Gate**: build

**Commit**: `test(notifications): cover the live bell in playwright`
