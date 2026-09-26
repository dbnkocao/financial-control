# Authentication Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/authentication/spec.md`
**Design**: none - gerador nativo do Rails + CRUD convencional (AD-006); decisões pequenas ficam nas tarefas
**Status**: Draft

Esta slice também monta o projeto (Phase 1), porque o repositório ainda não tem código Rails.

---

## Test Coverage Matrix

> Generated from project guidelines and spec - confirm before Execute. Guidelines found: `~/.claude/rules/cli.md` (comandos RSpec, RuboCop, Brakeman), `~/.claude/rules/principles.md` (SRP, serviços, sem side effect em callback), `.design/controle-de-gastos.md` (RSpec + Playwright só no caminho feliz), `.specs/STATE.md` AD-007. Sem testes existentes: strong defaults aplicados.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Model (validações, escopos, predicados) | unit | Toda validação e predicado; 1:1 com os ACs de validação; todo edge case listado | `spec/models/**/*_spec.rb` | `bundle exec rspec spec/models` |
| Service / Job | unit | Todos os ramos; 1:1 com os ACs de regra de negócio; todo edge case listado | `spec/services/**/*_spec.rb`, `spec/jobs/**/*_spec.rb` | `bundle exec rspec spec/services spec/jobs` |
| Controller / rota / view (inclui Turbo Stream e mailer) | integration (request spec) | Toda rota da tarefa: caminho feliz + todo edge case + erro (422, 404, redirect sem sessão); status e texto do spec | `spec/requests/**/*_spec.rb`, `spec/mailers/**/*_spec.rb` | `bundle exec rspec spec/requests spec/mailers` |
| Jornada ponta a ponta | e2e (Playwright via RSpec system spec) | Só a jornada REP-18 (slice reports) | `spec/system/**/*_spec.rb` | `bundle exec rspec spec/system` |
| Config / migration / infraestrutura | none | - (build gate only) | - | build gate only |

## Gate Check Commands

> Generated from `~/.claude/rules/cli.md` - confirm before Execute. Todos rodam no container `web` (AD-009); nos "Done when" abaixo, os comandos sem prefixo também rodam via `docker compose run --rm web`.

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | After tasks with unit tests only | `docker compose run --rm web bundle exec rspec spec/models spec/services spec/jobs` |
| Full | After tasks with integration/e2e tests | `docker compose run --rm web bundle exec rspec` |
| Build | After phase completion or config-only tasks | `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"` |

---

## Execution Plan

Phases are ordered and run sequentially - each phase completes before the next begins, and tasks within a phase execute in order.

### Phase 1: Foundation

Projeto Rails rodando com banco, RSpec e português.

```
T1 → T2 → T3
T2 → T4
```

### Phase 2: Authentication

Gerador nativo, validações do `User`, cadastro e redefinição de senha.

```
T5 → T6 → T7
T5 → T8
```

---

## Task Breakdown

### T1: Subir PostgreSQL local via Docker Compose

**What**: `compose.yaml` com serviço `postgres:17` (porta 5432, volume nomeado, usuário/senha de desenvolvimento) e `.ruby-version` `4.0.7`, com Ruby 4.0.7 instalado pelo RVM.
**Where**: `compose.yaml`
**Depends on**: None
**Reuses**: Docker já instalado na máquina; RVM já instalado (sem Ruby)
**Requirement**: AD-007

**Tools**:

- MCP: NONE
- Skill: NONE

**Done when**:

- [x] `docker compose up -d db` sobe e `pg_isready -h localhost` responde
- [x] `ruby -v` no diretório do projeto mostra 4.0.7
- [x] Gate check passes: `docker compose ps` mostra `db` healthy

**Tests**: none
**Gate**: build

**Commit**: `chore: add local postgres service and ruby version`

---

### T2: Gerar a aplicação Rails 8.1.4 dentro do container `web`

**What**: `Dockerfile.dev` (`ruby:4.0.7-slim`, `build-essential`, `git`, `libpq-dev`, `libyaml-dev`, `postgresql-client`, `poppler-utils`, usuário com UID/GID 1000) e serviço `web` no `compose.yaml` (código em `/app`, gems no volume `bundle`, porta 3000, `depends_on: db` healthy, variáveis `DATABASE_HOST`/`DATABASE_USERNAME`/`DATABASE_PASSWORD`); dentro dele, `rails _8.1.4_ new . --database=postgresql --skip-test --skip-system-test`, mantendo `.claude/`, `.agents/`, `.design/`, `.specs/` e o `tmp/` ignorado; `config/database.yml` lendo as variáveis do Compose.
**Where**: `Dockerfile.dev`, `compose.yaml`, `.` (esqueleto gerado pelo Rails)
**Depends on**: T1
**Reuses**: serviço `db` do T1; defaults do Rails 8.1 (Solid Queue, Solid Cable, Solid Cache, importmap, Propshaft, `rubocop-rails-omakase`, Brakeman)
**Requirement**: AD-006, AD-007, AD-008, AD-009

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] `docker compose run --rm web bin/rails db:prepare` cria os bancos de desenvolvimento e teste
- [x] `docker compose run --rm web bin/rails runner 'puts Rails.version, RUBY_VERSION'` imprime `8.1.4` e `4.0.7` (confirma a compatibilidade de AD-007)
- [x] `docker compose up -d web` e `curl -s -o /dev/null -w '%{http_code}' localhost:3000/up` responde 200
- [x] `.gitignore` continua ignorando `tmp/`; nenhum arquivo de `tmp/samples/` entra no stage
- [x] Gate check passes: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q"`

**Tests**: none
**Gate**: build

**Commit**: `chore: generate rails 8.1.4 application in docker`

---

### T3: Configurar RSpec e FactoryBot

**What**: `rspec-rails` e `factory_bot_rails` no grupo `:development, :test`; `bin/rails g rspec:install`; `spec/support/` carregado; FactoryBot syntax methods incluídos.
**Where**: `spec/rails_helper.rb`
**Depends on**: T2
**Reuses**: gerador `rspec:install`
**Requirement**: AD-007

**Tools**:

- MCP: NONE
- Skill: NONE

**Done when**:

- [x] `bundle exec rspec` roda e sai com 0 (0 examples)
- [x] Gate check passes: `bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec`

**Tests**: none
**Gate**: build

**Commit**: `chore: set up rspec and factory_bot`

---

### T4: Português como idioma e fuso da aplicação

**What**: `config.i18n.default_locale = :"pt-BR"`, `config.time_zone = "Brasilia"`, gem `rails-i18n` para mensagens de validação em português, `config/locales/pt-BR.yml` para textos próprios.
**Where**: `config/application.rb`
**Depends on**: T2
**Reuses**: `rails-i18n`
**Requirement**: Spec › Assumptions "Textos" (AUTH), design doc "textos de interface em português"

**Tools**:

- MCP: NONE
- Skill: NONE

**Done when**:

- [x] `bin/rails runner 'puts I18n.t("errors.messages.blank")'` imprime "não pode ficar em branco"
- [x] Gate check passes: `bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec`

**Tests**: none
**Gate**: build

**Commit**: `chore: default locale pt-BR and Brasilia time zone`

---

### T5: Gerar autenticação nativa e ajustar sessão

**What**: `bin/rails generate authentication`; ajustar `SessionsController#create` para responder 422 com "E-mail ou senha inválidos" (em vez de redirect), mensagem do `rate_limit` em português, `destroy` redirecionando para `/session/new`, layout com flash e botão "Sair", e `root` provisório redirecionando para `/accounts`.
**Where**: `app/controllers/sessions_controller.rb`
**Depends on**: None
**Reuses**: `Authentication` concern, `Current`, `Session` do gerador
**Requirement**: AUTH-06, AUTH-07, AUTH-08, AUTH-09, AUTH-10

**Tools**:

- MCP: NONE
- Skill: NONE

**Done when**:

- [ ] Request spec: login válido → 302 `root_path` e cookie de sessão (AUTH-06)
- [ ] Request spec: e-mail inexistente e senha errada → 422 com a mesma mensagem "E-mail ou senha inválidos", sem `Session` criada (AUTH-07)
- [ ] Request spec: `DELETE /session` apaga a `Session` e redireciona para `/session/new` (AUTH-08)
- [ ] Request spec: rota autenticada sem sessão → 302 `/session/new` (AUTH-09)
- [ ] Request spec: 11º `POST /session` em 3 minutos → redirect `/session/new` com "Tente novamente mais tarde." (AUTH-10; cache de teste configurado para o `rate_limit` contar)
- [ ] Gate check passes: `bundle exec rspec`
- [ ] Test count: 5+ exemplos novos passam, nenhum removido

**Tests**: integration
**Gate**: full

**Commit**: `feat(auth): native session authentication in portuguese`

---

### T6: Validações do User

**What**: normalização de `email_address` (`strip` + `downcase`, do gerador), formato de e-mail, unicidade com mensagem "E-mail já cadastrado", senha com 8 a 72 bytes, confirmação obrigatória no cadastro.
**Where**: `app/models/user.rb`
**Depends on**: T5
**Reuses**: `has_secure_password`, `normalizes` do gerador
**Requirement**: AUTH-02, AUTH-03, AUTH-04, AUTH-05, AUTH-15

**Tools**:

- MCP: NONE
- Skill: NONE

**Done when**:

- [ ] Model spec: " Fulano@X.com " é gravado como "fulano@x.com" e colide com "fulano@x.com" com erro "E-mail já cadastrado" (AUTH-02)
- [ ] Model spec: confirmação diferente invalida no campo `password_confirmation` (AUTH-03)
- [ ] Model spec: senha de 7 caracteres inválida, de 8 válida (AUTH-04)
- [ ] Model spec: e-mail vazio e "sem-arroba" inválidos no campo `email_address` (AUTH-05)
- [ ] Model spec: senha de 73 bytes inválida (AUTH-15)
- [ ] Gate check passes: `bundle exec rspec spec/models spec/services spec/jobs`
- [ ] Test count: 6+ exemplos novos passam, nenhum removido

**Tests**: unit
**Gate**: quick

**Commit**: `feat(auth): user email and password validations`

---

### T7: Endpoint de cadastro

**What**: `resource :registration, only: %i[new create]`, `RegistrationsController` (sem autenticação obrigatória) que cria o `User`, abre a sessão com `start_new_session_for` e redireciona para `/accounts/new`; inválido → 422 com o formulário e erros nos campos.
**Where**: `app/controllers/registrations_controller.rb`
**Depends on**: T6
**Reuses**: `Authentication#start_new_session_for` do gerador; validações do T6
**Requirement**: AUTH-01, AUTH-02, AUTH-03, AUTH-04, AUTH-05

**Tools**:

- MCP: NONE
- Skill: NONE

**Done when**:

- [ ] Request spec: cadastro válido cria `User` e `Session` e redireciona 302 para `/accounts/new` (AUTH-01)
- [ ] Request spec: e-mail repetido → 422, corpo contém "E-mail já cadastrado", `User.count` inalterado (AUTH-02)
- [ ] Request spec: confirmação diferente → 422, sem `User` (AUTH-03)
- [ ] Request spec: senha curta → 422, sem `User` (AUTH-04)
- [ ] Request spec: e-mail inválido → 422, sem `User` (AUTH-05)
- [ ] Gate check passes: `bundle exec rspec`
- [ ] Test count: 5+ exemplos novos passam, nenhum removido

**Tests**: integration
**Gate**: full

**Commit**: `feat(auth): user registration`

---

### T8: Redefinição de senha em português

**What**: ajustar `PasswordsController` e `PasswordsMailer` do gerador: aviso único "Se o e-mail estiver cadastrado, você receberá as instruções", e-mail enfileirado com `deliver_later`, sucesso com "Senha redefinida", token inválido com "Link de redefinição inválido ou expirado"; `config.action_mailer.delivery_method = :test` em desenvolvimento (e-mail só no log).
**Where**: `app/controllers/passwords_controller.rb`
**Depends on**: T5
**Reuses**: `PasswordsController`, `PasswordsMailer`, `User.find_by_password_reset_token!` do gerador
**Requirement**: AUTH-11, AUTH-12, AUTH-13, AUTH-14

**Tools**:

- MCP: NONE
- Skill: NONE

**Done when**:

- [ ] Request spec: e-mail cadastrado e não cadastrado recebem o mesmo redirect `/session/new` e o mesmo aviso (AUTH-11)
- [ ] Request spec: e-mail cadastrado enfileira `PasswordsMailer#reset` com link `/passwords/:token/edit`; não cadastrado não enfileira (AUTH-12)
- [ ] Request spec: token válido + senhas iguais troca a senha e redireciona para `/session/new` com "Senha redefinida" (AUTH-13)
- [ ] Request spec: token adulterado e token expirado (`travel 16.minutes`) → redirect `/passwords/new` com "Link de redefinição inválido ou expirado", senha inalterada (AUTH-14)
- [ ] Gate check passes: `bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec` (fim da Phase 2)
- [ ] Test count: 5+ exemplos novos passam, nenhum removido

**Tests**: integration
**Gate**: build

**Commit**: `feat(auth): password reset in portuguese`

---

## Phase Execution Map

```
Phase 1 → Phase 2

Phase 1:  T1 → T2 → T3
               T2 → T4
Phase 2:  T5 → T6 → T7
          T5 → T8
```

Execução sequencial na ordem T1…T8. 8 tarefas = um lote: execução inline, sem subagentes.

---

## Task Granularity Check

| Task | Scope | Status |
| ---- | ----- | ------ |
| T1: Postgres via Compose | 1 arquivo de infraestrutura + versão do Ruby | ✅ Granular |
| T2: `rails new` | esqueleto gerado (uma operação de gerador) | ⚠️ Muitos arquivos, mas é uma operação atômica e revertível |
| T3: RSpec | 1 configuração | ✅ Granular |
| T4: Locale pt-BR | 1 configuração + 1 arquivo de locale | ✅ Granular |
| T5: Gerador de autenticação + sessão | 1 gerador + 1 controller ajustado | ⚠️ Gerador cria vários arquivos; ajustes só no controller de sessão e no layout |
| T6: Validações do User | 1 model | ✅ Granular |
| T7: Cadastro | 1 endpoint | ✅ Granular |
| T8: Redefinição de senha | 1 controller + mailer do gerador | ✅ Granular (fluxo coeso) |

## Diagram-Definition Cross-Check

| Task | Depends On (task body) | Diagram Shows | Status |
| ---- | ---------------------- | ------------- | ------ |
| T1 | None | início da Phase 1 | ✅ Match |
| T2 | T1 | T1 → T2 | ✅ Match |
| T3 | T2 | T2 → T3 | ✅ Match |
| T4 | T2 | T2 → T4 | ✅ Match |
| T5 | None (Phase 1 completa) | início da Phase 2 | ✅ Match |
| T6 | T5 | T5 → T6 | ✅ Match |
| T7 | T6 | T6 → T7 | ✅ Match |
| T8 | T5 | T5 → T8 | ✅ Match |

## Test Co-location Validation

| Task | Code Layer Created/Modified | Matrix Requires | Task Says | Status |
| ---- | --------------------------- | --------------- | --------- | ------ |
| T1 | Infraestrutura | none | none | ✅ OK |
| T2 | Config / esqueleto | none | none | ✅ OK |
| T3 | Config | none | none | ✅ OK |
| T4 | Config | none | none | ✅ OK |
| T5 | Controller + view + model do gerador | integration | integration | ✅ OK |
| T6 | Model | unit | unit | ✅ OK |
| T7 | Controller + view + rota | integration | integration | ✅ OK |
| T8 | Controller + mailer | integration | integration | ✅ OK |
