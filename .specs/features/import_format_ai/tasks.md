# Import Format AI Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/import_format_ai/spec.md`
**Design**: `.design/formato-com-ia.md` (Shape e slices; sem `design.md` próprio)
**Status**: In Progress

---

## Test Coverage Matrix

> Gerado a partir do código, das guidelines e da spec. Guidelines encontradas:
> - `~/.claude/rules/cli.md`, `~/.claude/rules/principles.md` (services, DI pelo construtor)
> - skill `rails-dev`, com as exceções da memória (RSpec + FactoryBot, bigint + FK, services)
> - `.specs/STATE.md` AD-005, AD-009, AD-014, AD-015
> - `.specs/features/import_formats/tasks.md` (matriz da feature irmã)
>
> Piso: `spec/models/import_spec.rb`, `spec/requests/imports_spec.rb`, `spec/services/imports/process_spec.rb`, `spec/services/import_formats/preview_spec.rb`, `spec/initializers/regexp_timeout_spec.rb`.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Model (`Import`, `User`) | unit | Toda validação nova com o texto exato; associação; `status_label` e `account_name` | `spec/models/**/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/models` |
| Service (`ImportFormats::Generation`, `Imports::Process`) | unit (com banco) | Todos os ramos; 1:1 com IFA-17..IFA-38; payload do evento campo a campo | `spec/services/**/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/services` |
| Controller / rota / view | integration (request spec) | Toda rota tocada: caminho feliz, 422 com texto exato, 404 de outro usuário, dono com outro usuário presente (L-008) | `spec/requests/**/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/requests` |
| Browser | e2e (Playwright) | Opção de IA ausente sem modelo | `e2e/playwright/e2e/*.spec.ts` | `cd e2e && npx playwright test imports` |
| Initializer / config | unit | Leitura das variáveis de ambiente | `spec/initializers/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/initializers` |
| Migration | none | - (build gate only) | - | build gate only |

## Gate Check Commands

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | After tasks with unit tests only | `docker compose run --rm web bundle exec rspec spec/models spec/services spec/initializers spec/jobs` |
| Full | After tasks with integration/e2e tests | `docker compose run --rm web bundle exec rspec` |
| Build | After phase completion or config-only tasks | `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"` |

---

## Execution Plan

### Phase 1: Import do usuário (slice Import)

```
T1 → T2 → T3
```

### Phase 2: Geração e gravação (slices Generation e Process)

```
T4 → T5
```

---

## Task Breakdown

### T1: Gem `ruby_llm` e configuração do modelo

**What**: adicionar `ruby_llm` (2.1.1) ao Gemfile e criar `config/initializers/ruby_llm.rb`, com as chaves por provedor (credentials, senão ENV), `ollama_api_base` e `config.x.import_format_ai` (`model`, `provider` de `IMPORT_FORMAT_AI_MODEL`/`IMPORT_FORMAT_AI_PROVIDER`, `nil` se vazios).
**Where**: `config/initializers/ruby_llm.rb`
**Depends on**: None
**Reuses**: `config/initializers/regexp_timeout.rb`, `spec/initializers/regexp_timeout_spec.rb`
**Requirement**: IFA-20

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Spec: com `IMPORT_FORMAT_AI_MODEL`/`IMPORT_FORMAT_AI_PROVIDER` definidos, `config.x.import_format_ai` traz os dois; vazios viram `nil`
- [x] Gate check passes: quick
- [x] Test count: suíte anterior + novos, nenhum removido

**Tests**: unit
**Gate**: quick

**Commit**: `build(imports): add ruby_llm and import format ai configuration`

---

### T2: `imports.user_id`, `account_id` opcional e `new_account_name`

**What**: migração (FK `user_id` com backfill a partir de `accounts`, `account_id` nulo, `new_account_name`); `Import belongs_to :user` e `:account, optional: true`, com as validações de `new_account_name` (presença, "Nome já em uso") e de conta do mesmo usuário; `account_name`; `status_label` "Gerando formato com IA"; `User has_many :imports` direto; factory `:import` com `user` e trait `:with_new_account`; AD-016 em `STATE.md`.
**Where**: `app/models/import.rb`
**Depends on**: T1
**Reuses**: `Account` (uniqueness case-insensitive, `normalizes`), `spec/factories/imports.rb`
**Requirement**: IFA-05, IFA-06, IFA-11, IFA-14

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Model spec: sem conta e `new_account_name` em branco → erro "não pode ficar em branco" no campo (IFA-05)
- [x] Model spec: nome igual (maiúsculas/espaços) a `Account` ou `ImportFormat` do usuário → "Nome já em uso"; de outro usuário → válido (IFA-06)
- [x] Model spec: `user_id` obrigatório e a conta precisa ser do mesmo usuário (IFA-11)
- [x] Model spec: `status_label` em `processing` sem conta = "Gerando formato com IA", com conta = "Processando" (IFA-14)
- [x] Model spec: `account_name` devolve o nome da conta ou `new_account_name`
- [x] Migração: backfill de `user_id` a partir da conta
- [x] Gate check passes: full (a suíte toda usa a factory `:import`)
- [x] Test count: suíte anterior + novos, nenhum removido

**Tests**: unit
**Gate**: full

**Commit**: `feat(imports): import belongs to user and accepts a new account name`

---

### T3: Opção "Nova conta com IA" no controller e nas views

**What**: `ImportsController#new/#create` com o caminho de `new_account_name` (422 sem modelo, `Current.user.imports.new`), `new.html.erb` com o seletor "Origem" (`visibility_controller.js`), `index.html.erb` com `account_name`; request specs e um caso Playwright.
**Where**: `app/controllers/imports_controller.rb`
**Depends on**: T2
**Reuses**: `app/javascript/controllers/visibility_controller.js`, `field_tag`, `spec/requests/imports_spec.rb`
**Requirement**: IFA-01, IFA-02, IFA-03, IFA-04, IFA-07, IFA-08, IFA-09, IFA-10, IFA-12, IFA-13, IFA-15, IFA-16

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Request specs, um por AC listado, com status e texto exatos
- [x] Playwright: sem modelo, `/imports/new` não mostra "Nova conta com IA"
- [x] Gate check passes: full + `npx playwright test imports`
- [x] Test count: suíte anterior + novos, nenhum removido

**Tests**: integration
**Gate**: full

**Commit**: `feat(imports): offer a new account with ai on the import screen`

---

### T4: `ImportFormats::Generation`

**What**: service que gera um `ImportFormat` não salvo a partir do arquivo de um `Import`: schema por `file_type`, instruções com dicas e exemplos, texto cortado em 30 KB, até 3 chamadas na mesma conversa, validação, leitura, conferência de total, erros do provedor e o evento `import_format_generation.attempt`. `available?` passa a ler `config.x.import_format_ai`.
**Where**: `app/services/import_formats/generation.rb`
**Depends on**: None (Phase 1 inteira antes)
**Reuses**: `Importers.for`, `Importers::FailureMessage`, `PdfText`, `DefaultImportFormats::DEFINITIONS`, tag `:telemetry` (`spec/support/telemetry.rb`)
**Requirement**: IFA-17, IFA-18, IFA-19, IFA-20, IFA-21, IFA-22, IFA-23, IFA-24, IFA-25, IFA-26, IFA-27, IFA-28, IFA-29, IFA-30, IFA-31, IFA-32

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [ ] Spec com chat falso: os 3 formatos padrão como resposta, contra os 3 fixtures, são aceitos com as linhas e totais de `DefaultImportFormats` (IFA-22)
- [ ] Spec: cada falha de tentativa com a mensagem exata (IFA-23..IFA-28)
- [ ] Spec: a mensagem da falha vai na chamada seguinte; para na terceira (IFA-29, IFA-30)
- [ ] Spec: erro do provedor para sem nova chamada, com a mensagem exata (IFA-31)
- [ ] Spec: schema, instruções, texto cortado, `file_type`/`name` fora do modelo, modelo/provider (IFA-17..IFA-21)
- [ ] Spec: evento por chamada com cada campo do payload (IFA-32)
- [ ] Gate check passes: quick
- [ ] Test count: suíte anterior + novos, nenhum removido

**Tests**: unit
**Gate**: quick

**Commit**: `feat(import_formats): generate an import format with an llm`

---

### T5: `Imports::Process` sem conta

**What**: defaults preguiçosos no construtor e o ramo `process_new_account`: gera fora da transação, grava formato, conta, ligação do `Import`, transações e `complete` numa transação; trata `Generation::Failed`, nome tomado e erro inesperado.
**Where**: `app/services/imports/process.rb`
**Depends on**: T4
**Reuses**: `attributes_for`, `broadcast`, `CategoryMatcher`
**Requirement**: IFA-33, IFA-34, IFA-35, IFA-36, IFA-37, IFA-38

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [ ] Spec com geração falsa: sucesso cria formato e conta, liga o `Import`, insere transações com regra de categoria, `completed` com a contagem (IFA-34)
- [ ] Spec: falha da geração não cria nada e deixa `account_id`/`statement_due_on` nulos (IFA-35)
- [ ] Spec: nome tomado depois do upload → rollback e "Nome já em uso" (IFA-36)
- [ ] Spec: erro inesperado na gravação → rollback e "Erro inesperado ao processar o arquivo" (IFA-37)
- [ ] Spec: `Import` com conta não chama a geração (IFA-33); broadcast no início e no fim (IFA-38)
- [ ] Gate check passes: build
- [ ] Test count: suíte anterior + novos, nenhum removido

**Tests**: unit
**Gate**: build

**Commit**: `feat(imports): process an import without account through ai generation`

---

## Phase Execution Map

```
Phase 1 → Phase 2

Phase 1:  T1 ------→ T2 ------→ T3
Phase 2:  T4 ------→ T5
```

## Diagram-Definition Cross-Check

| Task | Depends On (task body) | Diagram Shows | Status |
| ---- | ---------------------- | ------------- | ------ |
| T1 | None | - | ✅ Match |
| T2 | T1 | T1 → T2 | ✅ Match |
| T3 | T2 | T2 → T3 | ✅ Match |
| T4 | None (Phase 1 antes) | - | ✅ Match |
| T5 | T4 | T4 → T5 | ✅ Match |

## Test Co-location Validation

| Task | Code Layer Created/Modified | Matrix Requires | Task Says | Status |
| ---- | --------------------------- | --------------- | --------- | ------ |
| T1 | Initializer | unit | unit | ✅ OK |
| T2 | Model + migration + factory | unit | unit | ✅ OK |
| T3 | Controller / view / browser | integration + e2e | integration (+ Playwright no Done when) | ✅ OK |
| T4 | Service | unit | unit | ✅ OK |
| T5 | Service | unit | unit | ✅ OK |
