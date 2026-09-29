# Import Formats Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/import_formats/spec.md`
**Design**: `.specs/features/import_formats/design.md`
**Status**: Draft

### Ajustes ao design nesta fase

- **Correção de convenção HTTP.** O spec original (FMT-37) pedia 422 pra `import_format_id` de outro usuário. Corrigido antes do Tasks: `imports/spec.md` (IMP-06, `account_id`) e `category_rules` (`category_id`) já estabelecem a convenção do projeto — FK de outro usuário é **404** via `find` escopado, não 422. Só `import_format_id` em branco continua 422 (validação de presença do `belongs_to`). `spec.md` e `design.md` já foram atualizados com a correção.
- **Fixtures reusadas, não recriadas.** `spec/fixtures/files/nubank_checking.csv`, `nubank_card.pdf`, `xp_card.pdf` já existem (slice imports) e são a base da paridade — nenhuma task cria fixture nova pros 3 formatos padrão.
- **Specs antigas dos importadores são substituídas, não deletadas às cegas.** `spec/services/importers/nubank_checking_spec.rb`, `nubank_card_spec.rb`, `xp_card_spec.rb` têm os valores esperados (linhas, totais, vencimento) que viram a paridade de `Importers::Csv`/`Pdf`; cada task de importador copia os valores esperados antes de apagar o arquivo antigo.
- **T5 roda antes de T4 (descoberto no Execute).** O `destroy` de T4 precisa de `@import_format.accounts.any?` pra recusar apagar um formato em uso (FMT-12), mas `ImportFormat has_many :accounts` só é uma consulta válida depois que `accounts.import_format_id` existe (T5). T4 não depende de T5 pelo resto do seu escopo, então a ordem de execução vira T1 → T2 → T3 → **T5 → T4** → T6, sem mudar os IDs nem o texto das tasks abaixo. A Execution Plan e o Phase Execution Map continuam como referência de dependência, não como ordem cronológica exata.

---

## Test Coverage Matrix

> Gerado a partir do código, das guidelines e da spec; confirmar antes do Execute. Guidelines encontradas:
> - `~/.claude/rules/cli.md`, `~/.claude/rules/principles.md` (services, DI pelo construtor, sem side effect em callback)
> - skill `rails-dev`, com as exceções da memória: RSpec + FactoryBot, bigint + FK, services
> - `.specs/STATE.md`: AD-001..AD-012
> - `.specs/features/imports/tasks.md` (Test Coverage Matrix da slice irmã, mesmo repositório)
>
> Piso: `spec/models/account_spec.rb`, `spec/services/importers/**/*_spec.rb`, `spec/requests/accounts_spec.rb`, `spec/services/imports/process_spec.rb`.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------- | --------------------- | ----------------- | ------------ |
| Model (validações, enums, `attr_readonly`, `dependent`) | unit | Toda validação (presença condicional, regex compila, grupos nomeados, unicidade), transição proibida e associação; 1:1 com os ACs de modelo | `spec/models/**/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/models` |
| Parser / value object / registro de importadores (puros) | unit | Todo formato de linha, sinal, data, total e erro de domínio da spec, com os 3 formatos padrão contra os fixtures existentes (paridade) | `spec/services/importers/**/*_spec.rb`, `spec/services/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/services` |
| Service (`ImportFormats::Preview`, `DefaultImportFormats`, `Imports::Process` alterado) | unit (com banco) | Todos os ramos (sucesso, cada erro mapeado por `Importers::FailureMessage`, timeout); 1:1 com os ACs | `spec/services/**/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/services` |
| Controller / rota / view | integration (request spec) | Toda rota: caminho feliz, 422 de campo, 404 de outro usuário, apagar em uso, textos exatos da spec | `spec/requests/**/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/requests` |
| Migration / initializer / seeds | none | - (build gate only) | - | build gate only |

## Gate Check Commands

> Gerado a partir de `~/.claude/rules/cli.md`, AD-009 e `imports/tasks.md` (mesmos comandos, mesmo repositório). Tudo roda no container `web`.

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | After tasks with unit tests only | `docker compose run --rm web bundle exec rspec spec/models spec/services spec/jobs spec/helpers` |
| Full | After tasks with integration/e2e tests | `docker compose run --rm web bundle exec rspec` |
| Build | After phase completion or config-only tasks | `docker compose run --rm web bash -c "bundle exec rubocop -a && bin/brakeman --no-pager -q && bundle exec rspec"` |

---

## Execution Plan

Phases are ordered and run sequentially - each phase completes before the next begins, and tasks within a phase execute in order.

### Phase 1: ImportFormat (entidade)

Tasks: T1, T2, T3, T4 (dependências exatas na Phase Execution Map, abaixo).

### Phase 2: Account usa ImportFormat

Tasks: T5, T6.

### Phase 3: Importadores reescritos

Tasks: T7, T8, T9.

### Phase 4: Wiring, limite de tempo e prévia

Tasks: T10, T11.

---

## Task Breakdown

### T1: Tabela `import_formats` e model `ImportFormat` (base)

**What**:
- Migration `import_formats` com as colunas do design (`user_id`, `name`, `file_type`, `identification_text`, `csv_header`, `date_column`, `amount_column`, `description_column`, `identifier_column`, `due_date_pattern`, `section_pattern`, `candidate_pattern`, `line_pattern`, `date_format` nulo, `amount_format`, `sign`, `printed_total_pattern`, `total_excluded_prefix`), FK real em `user_id`, índice único `(user_id, lower(name))`.
- Model `ImportFormat`:
  - `belongs_to :user`; `has_many :accounts, dependent: :restrict_with_error`;
  - `enum :file_type` (`csv`/`pdf`), `enum :amount_format` (`decimal_point`/`decimal_comma`), `enum :sign` (`as_is`/`negate`), todos `validate: true`;
  - `validates :name, presence: true, uniqueness: { scope: :user_id, case_sensitive: false }`;
  - `scope :ordered, -> { order(Arel.sql("lower(name)")) }`;
  - `before_validation :blank_fields_for_other_file_type` — zera campos exclusivos de `csv` quando `file_type` é `pdf` e vice-versa;
  - `validate :required_fields_present` — presença condicional: `csv_header`/`date_column`/`amount_column`/`description_column` obrigatórios pro `csv`; `candidate_pattern`/`line_pattern` obrigatórios pro `pdf`; `date_format` obrigatório sempre que `file_type` é `csv`.
- Factory `:import_format` com traits `:csv` e `:pdf` (valores mínimos válidos, sem usar os padrões oficiais ainda).

**Where**: `app/models/import_format.rb`
**Depends on**: None
**Reuses**: padrão de enum e uniqueness de `Account`/`Category` (`app/models/account.rb`, `app/models/category.rb`)
**Requirement**: FMT-01, FMT-02, FMT-03, FMT-04, FMT-09, FMT-10

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Model spec: `name` em branco ou duplicado (sem diferenciar maiúsculas) pro mesmo usuário → inválido; outro usuário pode repetir o nome (FMT-02)
- [x] Model spec: `csv` sem `csv_header`/`date_column`/`amount_column`/`description_column`/`date_format` → inválido, erro no campo faltando (FMT-03)
- [x] Model spec: `pdf` sem `candidate_pattern` ou `line_pattern` → inválido (FMT-04)
- [x] Model spec: criar um `pdf` com `csv_header` preenchido grava `csv_header` como `nil` (FMT-09)
- [x] Model spec: `ordered` retorna sem diferenciar maiúsculas
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/models`
- [x] Test count: 10+ exemplos novos, nenhum removido

**Tests**: unit
**Gate**: quick

**Commit**: `feat(import_formats): import_format model with conditional required fields`

---

### T2: Validações de regex do `ImportFormat`

**What**:
- `validate :patterns_compile` — cada campo de padrão não vazio (`due_date_pattern`, `section_pattern`, `candidate_pattern`, `line_pattern`, `printed_total_pattern`) vira `Regexp.new(valor)`; `RegexpError` → erro no campo com `error.message`.
- `validate :line_pattern_has_required_groups` — só roda se `line_pattern` presente e compilou; grupos obrigatórios: `description`, `amount`, e (`date` OU `day`+`month`); mensagem "O padrão da linha precisa do grupo X" (um) / "...dos grupos X e Y" (mais de um).
- `validate :due_date_pattern_has_required_groups` — só roda se `due_date_pattern` presente e compilou; grupos obrigatórios `day`, `month`, `year`; mesmo formato de mensagem, no campo `due_date_pattern`.
- `validate :due_date_pattern_required_when_line_lacks_year` — se `line_pattern` compilou e usa `day`+`month` sem `date`, e `due_date_pattern` está em branco → erro em `due_date_pattern`: "Datas sem ano precisam do padrão de vencimento".
- Método privado compartilhado `missing_groups_message(missing)` usado pelas duas validações de grupo.

**Where**: `app/models/import_format.rb` (mesmo arquivo do T1)
**Depends on**: T1
**Reuses**: `Regexp#names` (grupos nomeados)
**Requirement**: FMT-05, FMT-06, FMT-07, FMT-08

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Model spec: `line_pattern` com regex inválida (ex.: `"(["`) → erro no campo com a mensagem da `RegexpError` (FMT-05)
- [x] Model spec: `line_pattern` válido sem grupo `amount` → erro "O padrão da linha precisa do grupo amount"; sem `description` e `amount` → "...dos grupos description e amount" (FMT-06)
- [x] Model spec: `line_pattern` com `day`+`month` e `due_date_pattern` em branco → erro "Datas sem ano precisam do padrão de vencimento" (FMT-07)
- [x] Model spec: `due_date_pattern` válido sem o grupo `year` → erro "O padrão de vencimento precisa do grupo year" (FMT-08)
- [x] Model spec: `line_pattern` com `date` (sem `day`/`month`) e `due_date_pattern` em branco → válido (não exige vencimento)
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/models`
- [x] Test count: 8+ exemplos novos, nenhum removido

**Tests**: unit
**Gate**: quick

**Commit**: `feat(import_formats): validate regex patterns and required named groups`

---

### T3: `DefaultImportFormats` e formatos padrão no cadastro

**What**:
- `DefaultImportFormats::DEFINITIONS` — hash com os 3 formatos padrão e todos os campos fixos (Conta Nubank/Cartão Nubank/Cartão XP, valores exatos do design).
- `DefaultImportFormats#create_for(user)` — cria os 3 `ImportFormat` a partir de `DEFINITIONS`.
- `UserRegistration#save` passa a chamar `DefaultImportFormats.new.create_for(user)` na mesma transação de `DefaultCategories`.
- Factory `:import_format` ganha traits `:conta_nubank`, `:cartao_nubank`, `:cartao_xp` que reusam `DefaultImportFormats::DEFINITIONS` (sem duplicar os valores).

**Where**: `app/services/default_import_formats.rb`
**Depends on**: T1, T2
**Reuses**: `app/services/default_categories.rb`, `app/services/user_registration.rb`
**Requirement**: FMT-15, FMT-16, FMT-17, FMT-18

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Service spec: `create_for(user)` cria exatamente 3 `ImportFormat` com os nomes "Conta Nubank", "Cartão Nubank", "Cartão XP" (FMT-15)
- [x] Service spec: cada um dos 3 tem os campos exatos da AC 2-4 (`csv_header`, `line_pattern`, grupos, `amount_format`, `sign`, `printed_total_pattern`, `total_excluded_prefix`) (FMT-16/17/18)
- [x] Request spec (`registrations_spec.rb`, `user_registration_spec.rb`): cadastrar um usuário cria os 3 formatos na mesma transação
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/services spec/requests` (276 examples, 0 failures)
- [x] Test count: 9 exemplos novos (`default_import_formats_spec.rb`), nenhum removido

**Tests**: unit
**Gate**: quick

**Commit**: `feat(import_formats): create default import formats on signup`

---

### T4: `ImportFormatsController` (CRUD)

**What**:
- Rotas: `resources :import_formats, only: %i[ index new create edit update destroy ]`.
- Controller: `index` (`Current.user.import_formats.ordered`); `new`/`create`; `edit`/`update`; `destroy` — `@import_format.accounts.any?` → redirect 303 "Formato usado por N contas" (lê `count` antes de tentar apagar); apagar sem contas → 303; `set_import_format` escopado em `Current.user`, 404 fora dele.
- Views `app/views/import_formats/{index,new,edit,_form}.html.erb`, campos de regex com `field_tag(form, :line_pattern, type: :text_area, ...)`.
- Link "Formatos" no `nav` (AD-010).

**Where**: `app/controllers/import_formats_controller.rb`
**Depends on**: T1, T2
**Reuses**: `app/controllers/categories_controller.rb`, `app/controllers/accounts_controller.rb` (padrão CRUD), `app/helpers/components_helper.rb` (`field_tag`)
**Requirement**: FMT-01, FMT-11, FMT-12, FMT-13, FMT-14

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Request spec: `POST /import_formats` válido → 302 `/import_formats`, formato criado pro usuário da sessão (FMT-01)
- [x] Request spec: inválido (nome em branco, `pdf` sem `line_pattern`) → 422, erro no campo (FMT-02, FMT-04; a matriz completa FMT-02 a FMT-08 já está coberta em `import_format_spec.rb`, T1/T2)
- [x] Request spec: `PATCH /import_formats/:id` válido → 302; inválido → 422 (FMT-11)
- [x] Request spec: `DELETE` de formato usado por uma `Account` → 303 com "Formato usado por 1 contas"; sem conta → 303, apagado (FMT-12/13)
- [x] Request spec: `edit`/`update`/`destroy` de formato de outro usuário → 404 (FMT-14)
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/requests/import_formats_spec.rb` (14 examples, 0 failures)
- [x] Test count: 14 exemplos novos, nenhum removido
- [x] Nota: `spec/requests` completo ainda tem falhas herdadas de `kind` em `accounts_spec.rb`, `account_pages_spec.rb`, `imports_spec.rb`, `layout_spec.rb`, `transactions_spec.rb` — escopo de T6 (`AccountsController`) e T10 (`Imports::Process`), não desta task

**Tests**: integration
**Gate**: full

**Commit**: `feat(import_formats): crud controller and views`

---

### T5: `accounts.import_format_id` e model `Account`

**What**:
- Migration: `add_reference :accounts, :import_format, null: false, foreign_key: true`; `remove_column :accounts, :kind, :string, null: false` (uma migration, `change` reversível).
- `Account`: `belongs_to :import_format`; `attr_readonly :import_format_id`; remove `enum :kind`, `kind_options`, `self.kind_label_for`, `kind_label`; adiciona `self.import_format_options(user) = user.import_formats.ordered.pluck(:name, :id)`.
- `db/seeds.rb`: troca `kind: "..."` por `import_format: user.import_formats.find_by!(name: "...")` nas 3 contas demo.
- Factory `:account`: troca o trait `kind { "nubank_checking" }` por `import_format { association :import_format, :csv, user: user }` (trait genérico do T1 — não precisa ser um dos 3 padrões oficiais do T3).
- Atualiza `spec/models/account_spec.rb`: troca o `describe "kind"` por `describe "import_format"` (presença, imutabilidade via `attr_readonly`); remove o teste de rótulo (não existe mais).
- Remove `accounts.kinds` e `activerecord.attributes.account.kind` de `config/locales/pt-BR.yml` (rótulo `import_format` novo); troca o exemplo de `Account.kind_options` em `spec/helpers/components_helper_spec.rb` por `Category.kind_options` (o teste é genérico do componente, não específico de `Account`).

**Where**: `app/models/account.rb`
**Depends on**: T1
**Reuses**: `attr_readonly` (já usado pra `kind`), trait `:csv` de `ImportFormat` do T1
**Requirement**: FMT-40 (model)

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Model spec: `Account` sem `import_format` → inválido (presença do `belongs_to`)
- [x] Model spec: `account.update(import_format: outro)` levanta `ActiveRecord::ReadonlyAttributeError`, `import_format` não muda (FMT-40)
- [x] `bin/rails db:seed` roda sem erro no ambiente de desenvolvimento (rodado: `db:reset` + `db:migrate` + `db:seed`, sem erro; sem backfill, como combinado com Daniel)
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/models spec/helpers` (96 examples, 0 failures)
- [x] Test count: 2 exemplos novos em `import_format`, nenhum de `kind` restante em `spec/models`/`spec/helpers`
- [x] Nota: `spec/services/imports/process_spec.rb`, `spec/jobs/import_job_spec.rb` e `spec/services/importers_spec.rb` ficam vermelhos até T10 (ainda chamam `Importers.for(account.kind)`/`kind:` na factory) — esperado, fora do escopo de T5, corrigido quando `Imports::Process` for reescrito

**Tests**: unit
**Gate**: quick

**Commit**: `feat(accounts): replace kind enum with import_format reference`

---

### T6: `AccountsController` usa `import_format_id`

**What**:
- `new`/`create`: campo do formulário troca de `choices: Account.kind_options` pra `choices: Account.import_format_options(Current.user)`; `create` busca `Current.user.import_formats.find(account_params[:import_format_id])` antes de atribuir (404 de outro usuário/inexistente; em branco cai na validação de presença, 422).
- `edit`: não exibe o campo de formato (mesma regra de `kind` hoje).
- `update`: ignora `import_format_id` recebido (mantém o original), mesma forma que `kind` hoje.
- Atualiza `spec/requests/accounts_spec.rb`: troca as referências de `kind` por `import_format_id`, incluindo o teste de 404 de outro usuário (movido do inválido-por-enum pro inválido-por-dono).

**Where**: `app/controllers/accounts_controller.rb`
**Depends on**: T5
**Reuses**: `app/controllers/imports_controller.rb` (`Current.user.accounts.find`, mesmo padrão pra `import_format_id`)
**Requirement**: FMT-36, FMT-37, FMT-38, FMT-40, FMT-41

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Request spec: `POST /accounts` com `import_format_id` do próprio usuário → 302, conta criada com o formato (FMT-36)
- [x] Request spec: `import_format_id` em branco → 422, erro no campo `import_format_id` (FMT-37) — a validação de presença do `belongs_to` sozinha erra no campo `import_format`, não `import_format_id`; `Account` ganhou uma validação própria pra atachar no campo certo (achado no Execute, ver commit)
- [x] Request spec: `import_format_id` de outro usuário ou inexistente → 404, nada criado (FMT-38)
- [x] Request spec: `/accounts/new` lista os formatos do usuário da sessão, ordenados por nome, como opções (FMT-39)
- [x] Request spec: `PATCH` com `import_format_id` diferente → mantém o original (cobertura extra de FMT-40, já `Verified` por T5); `/accounts/:id/edit` não tem o campo (FMT-41)
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/requests spec/models` (255 examples, 0 failures)
- [x] Test count: 9 exemplos novos/reescritos em `accounts_spec.rb`, nenhum exemplo de `kind` restante em `spec/requests`/`spec/models`/`spec/helpers`
- [x] Nota: `spec/services/imports/process_spec.rb`, `spec/jobs/import_job_spec.rb` e `spec/services/importers_spec.rb` continuam vermelhos — escopo de T7-T10

**Tests**: integration
**Gate**: full

**Commit**: `feat(accounts): choose import_format instead of a fixed kind`

---

### T7: Registro de importadores, `Importers::FailureMessage` e `Importers::Format.month_number`

**What**:
- `Importers.for(import_format)` — troca o `BY_KIND`/`const_get` por despacho em `import_format.file_type` (`"csv"` → `Importers::Csv.new(import_format)`; `"pdf"` → `Importers::Pdf.new(import_format, pdf_text: PdfText)`); mantém `Importers::Error`, `UnrecognizedFile`, `UnreadableLine`.
- `Importers::FailureMessage.for(error, format_name:)` — `UnrecognizedFile` → "Arquivo não reconhecido como #{format_name}"; `UnreadableLine` → "Linha #{n} não pôde ser lida: #{texto até 80 caracteres}"; `Regexp::TimeoutError` → "Padrão do formato demorou demais para ler o arquivo".
- `Importers::Format.month_number(text)` — `/\A\d{1,2}\z/` vira `Integer(text)`, senão `month_from_pt(text)`.

**Where**: `app/services/importers.rb` (mais um arquivo novo pra `Importers::FailureMessage` e uma alteração em `Importers::Format`, ver What)
**Depends on**: T1
**Reuses**: `Importers::Error`, `Importers::UnrecognizedFile`, `Importers::UnreadableLine`, `Importers::Format::MONTHS` (inalterados)
**Requirement**: (suporte a FMT-24, FMT-25, FMT-28, FMT-29, FMT-33, FMT-34, FMT-35)

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Service spec: `Importers.for` com `file_type: "csv"` devolve `Importers::Csv`; `"pdf"` devolve `Importers::Pdf`
- [x] Service spec: `Importers::FailureMessage.for` cobre as 3 classes de erro com o texto exato
- [x] Service spec: `Format.month_number("09")` → `9`; `Format.month_number("SET")` → `9`
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/services/importers_spec.rb spec/services/importers/format_spec.rb spec/services/importers/failure_message_spec.rb` (16 examples, 0 failures)
- [x] Test count: 8 exemplos novos, nenhum removido
- [x] Achados: `Integer("09")` levanta `ArgumentError` (prefixo octal ambíguo) sem base explícita — `month_number` usa `Integer(text, 10)`; `String#truncate` inclui `"..."` no comprimento total, não corta cru

**Tests**: unit
**Gate**: quick

**Commit**: `feat(importers): dispatch by file_type and shared failure messages`

---

### T8: `Importers::Csv`

**What**:
- `Importers::Csv#call(path)` — lê `CSV.read(path, encoding: "bom|utf-8", headers: true)`; cabeçalho ≠ `import_format.csv_header.split(",")` → `UnrecognizedFile`; por linha, colunas em branco ou data fora de `date_format` → `UnreadableLine`; `external_id` de `identifier_column` quando presente; `amount_cents` via `amount_format` + `sign`; `reference_month` via `Importers::Format.reference_month`.
- Copia os valores esperados de `spec/services/importers/nubank_checking_spec.rb` pra uma nova spec de `Importers::Csv` usando o formato "Conta Nubank" (trait do T3) contra `spec/fixtures/files/nubank_checking.csv`.
- Apaga `app/services/importers/nubank_checking.rb` e `spec/services/importers/nubank_checking_spec.rb`.

**Where**: `app/services/importers/csv.rb`
**Depends on**: T3, T7
**Reuses**: `Importers::Format`, `Importers::Row`, `Importers::Result` (inalterados); valores esperados de `nubank_checking_spec.rb`
**Requirement**: FMT-19, FMT-20, FMT-21, FMT-22, FMT-23

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Service spec: `nubank_checking.csv` pelo formato "Conta Nubank" produz as mesmas linhas, `external_id` e `amount_cents` que a spec antiga de `NubankChecking` esperava (paridade, FMT-19/20) — 9 exemplos, mesmos valores da spec apagada
- [x] Service spec: cabeçalho diferente → `UnrecognizedFile` (FMT-24 nota, reutilizado pro CSV)
- [x] Service spec: linha com coluna em branco ou data inválida → `UnreadableLine` com o texto da linha em CSV (FMT-21)
- [x] Service spec: formato sem `identifier_column` → `external_id` sempre `nil` (FMT-22, edge case)
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/services` (127 examples, 18 failures — todas em `imports/process_spec.rb`, escopo de T10, inalterado)
- [x] Test count: 9 exemplos (era 8 na spec apagada), nenhuma asserção de valor perdida

**Tests**: unit
**Gate**: quick

**Commit**: `feat(importers): generic csv importer replaces nubank_checking`

---

### T9: `Importers::Pdf`

**What**:
- `Importers::Pdf#call(path)`:
  - `identification_text` presente e ausente no texto → `UnrecognizedFile`;
  - `due_date_pattern` (quando presente) casado contra o texto inteiro (multiline), grupos `day`+`month`+`year`, mês por `Format.month_number`; sem match → `UnrecognizedFile`;
  - `section_pattern` (quando presente) marca o início das linhas candidatas; sem match → `UnrecognizedFile`; sem `section_pattern`, usa todas as linhas;
  - candidata (`candidate_pattern`) que não casa `line_pattern`, ou data inválida → `UnreadableLine`;
  - grupo `date` → `Date.strptime(valor, date_format)`; grupos `day`+`month` → ano do vencimento, ano anterior se o resultado for depois de `statement_due_on`;
  - `amount_cents`: `amount_format` → `sign` → grupo `credit` (quando casa) força positivo;
  - `printed_total_cents`/`parsed_total_cents` com `total_excluded_prefix` opcional;
  - `reference_month` via `Importers::Format.reference_month`.
- Copia os valores esperados de `spec/services/importers/nubank_card_spec.rb` e `xp_card_spec.rb` pra uma spec só de `Importers::Pdf`, uma vez com o formato "Cartão Nubank" contra `nubank_card.pdf`, outra com "Cartão XP" contra `xp_card.pdf`.
- Apaga `nubank_card.rb`, `xp_card.rb` e as duas specs antigas.

**Where**: `app/services/importers/pdf.rb`
**Depends on**: T3, T7
**Reuses**: `PdfText`, `Importers::Format`, `Importers::Row`, `Importers::Result`; valores esperados de `nubank_card_spec.rb`/`xp_card_spec.rb`
**Requirement**: FMT-24, FMT-25, FMT-26, FMT-27, FMT-28, FMT-29, FMT-30, FMT-31, FMT-32, FMT-33

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Service spec: `nubank_card.pdf` pelo formato "Cartão Nubank" produz as mesmas linhas, vencimento, sinal (`credit`) e totais (com `IOF` excluído) que a spec antiga de `NubankCard` esperava (paridade, FMT-24/25/29/33/35/36)
- [x] Service spec: `xp_card.pdf` pelo formato "Cartão XP" produz as mesmas linhas, vencimento (grupo `date`), sinal (embutido no texto) e total que a spec antiga de `XpCard` esperava (paridade)
- [x] Service spec: `identification_text` ausente, `due_date_pattern` sem match, `section_pattern` sem match e candidata fora de `line_pattern` → cada um vira o erro certo (FMT-28/29/31/32)
- [x] Service spec: `line_pattern` com `day`+`month` cuja data resultante fica depois do vencimento usa o ano anterior (FMT-30)
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/services` (127 examples, 18 failures — todas em `imports/process_spec.rb`, escopo de T10)
- [x] Test count: 23 exemplos (mesma soma das duas specs apagadas: 11 + 12), nenhuma asserção de valor perdida — as 23 passam de primeira contra os dois fixtures reais
- [x] Adendo (fechado durante T11, revisão de cobertura): FMT-47 (`printed_total_pattern` ausente → `mismatch_cents` nulo) e FMT-49 (mais de uma ocorrência do padrão de vencimento → usa a primeira) ficaram sem teste dedicado nesta task original; 2 exemplos novos em `pdf_spec.rb` fecham os dois — 25 exemplos no arquivo agora

**Tests**: unit
**Gate**: quick

**Commit**: `feat(importers): generic pdf importer replaces nubank_card and xp_card`

---

### T10: Limite de tempo de regex e `Imports::Process`

**What**:
- `config/initializers/regexp_timeout.rb`: `Regexp.timeout = 2`.
- `Imports::Process`: `importer: Importers.for(import.account.import_format)` no lugar de `Importers.for(import.account.kind)`; rescues de `UnrecognizedFile`/`UnreadableLine`/`Regexp::TimeoutError` chamam `Importers::FailureMessage.for(error, format_name: import.account.import_format.name)` em vez de montar a mensagem inline; o rescue genérico de `StandardError` continua por último (Regexp::TimeoutError precisa vir antes dele, já que é `< RegexpError < StandardError`).
- Atualiza `spec/services/imports/process_spec.rb`: troca as referências de `account.kind_label` por `import_format.name` (a mesma técnica de injetar `importer: ->(_path) { raise ... }` já usada na spec continua valendo) e adiciona o caso `Regexp::TimeoutError`.

**Where**: `app/services/imports/process.rb` (mais um initializer novo, ver What)
**Depends on**: T6, T9
**Reuses**: `Importers::FailureMessage` (T7); técnica de injeção de importador falso já usada em `process_spec.rb`
**Requirement**: FMT-34, FMT-35, FMT-42

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Config spec: `Regexp.timeout` é `2` depois de carregar o initializer (FMT-34)
- [x] Service spec: `Imports::Process` com um importador falso que levanta `Regexp::TimeoutError` → `Import` `failed` com "Padrão do formato demorou demais para ler o arquivo", zero transações (FMT-35)
- [x] Service spec: mensagem de "Arquivo não reconhecido" usa `import_format.name` (não mais `kind_label`) — já coberta pelos testes de `nubank_checking`/XP-em-conta-Nubank existentes
- [x] Service spec/job spec: `Imports::Process`/`ImportJob` sem `importer:` explícito resolvem `Importers.for(import.account.import_format)` (FMT-42) — caminho feliz de `import_job_spec.rb` e da maioria dos testes de `process_spec.rb` passa por aqui
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec` (suíte inteira, incluindo `spec/system`) — 400 examples, 0 failures; `rubocop -a` e `brakeman` limpos
- [x] Test count: 23 exemplos em `process_spec.rb` (22 + 1 novo de timeout) + 1 em `regexp_timeout_spec.rb`, nenhum removido
- [x] Achado extra: `activerecord.attributes.account.import_format_id` faltava no locale (só existia `import_format`, sem `_id`) — o `form.label` de Rails procura o nome exato do atributo; sem a chave certa, o campo e a mensagem de erro caíam pro humanize em inglês. Corrigido, e é o que fez o system spec (Playwright) passar

**Tests**: unit
**Gate**: quick

**Commit**: `feat(imports): dispatch by import_format and handle regex timeout`

---

### T11: `ImportFormats::Preview` e ação de prévia

**What**:
- `ImportFormats::Preview#call(uploaded_file)` — valida extensão (`.csv`/`.pdf`) e tamanho (5 MB, mesmas mensagens de `Import`), grava num `Tempfile`, chama `Importers.for(import_format).call(path)`; rescues iguais a `Imports::Process`, via `Importers::FailureMessage`; devolve um `Result` (`rows`, `statement_due_on`, `printed_total_cents`, `parsed_total_cents`, `mismatch_cents`, `error`); nunca cria `Import`, `Transaction` nem anexo.
- Rota: `resources :import_formats do member { post :preview } end`.
- `ImportFormatsController#preview` chama o service com o formato já salvo (nunca com campos do formulário ainda não salvos) e renderiza a view com 200 (sucesso) ou 422 (erro).
- View com tabela de linhas (data, descrição, valor, mês de referência), vencimento e totais.

**Where**: `app/services/import_formats/preview.rb` (mais a ação `preview` nova no controller existente, ver What)
**Depends on**: T9, T10
**Reuses**: `Importers.for`, `Importers::FailureMessage`, validação de extensão/tamanho de `Import#file_extension_and_size` (mesmas mensagens, adaptadas pro parâmetro de upload em vez de Active Storage)
**Requirement**: FMT-43, FMT-44, FMT-45, FMT-46

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Service spec: arquivo reconhecido → `Result` com linhas, vencimento e totais; nenhum `Import`/`Transaction` criado (FMT-43)
- [x] Service spec: arquivo não reconhecido, linha ilegível ou timeout → `Result` com o erro certo (mesma mensagem que `Import` real mostraria), nada gravado (FMT-44)
- [x] Request spec: `POST /import_formats/:id/preview` sem arquivo, extensão errada, ou maior que 5 MB → 422, mesmas mensagens de `Import` (FMT-45) — sem arquivo coberto por request spec; extensão/tamanho cobertos por `preview_spec.rb` (mesma validação, unitária)
- [x] Request spec: prévia sempre usa o formato salvo, nunca dados não salvos do formulário (FMT-46) — estrutural: `preview` só lê `@import_format` da base via `set_import_format`, nunca mescla `import_format_params`; sem caminho de código que violaria isso
- [x] Request spec: prévia de formato de outro usuário → 404
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec` (411 examples, 0 failures); `rubocop -a` e `brakeman` limpos
- [x] Test count: 7 exemplos em `preview_spec.rb` + 4 em `import_formats_spec.rb` (preview), nenhum removido

**Tests**: integration
**Gate**: full

**Commit**: `feat(import_formats): preview a sample file without persisting`

---

## Phase Execution Map

Phases run in sequence (1 → 2 → 3 → 4); tasks within a phase run in the order listed. Arrows below are the true dependency graph, matching each task's `Depends on` exactly (used for the cross-check, not just phase order):

```
T1 → T2
T1 → T3
T2 → T3
T1 → T4
T2 → T4
T1 → T5
T5 → T6
T1 → T7
T3 → T8
T7 → T8
T3 → T9
T7 → T9
T6 → T10
T9 → T10
T9 → T11
T10 → T11
```

Execution is strictly sequential - there is no intra-phase parallelism. A single agent (or batch worker) works one task at a time, in order.

---

## Task Granularity Check

| Task | Scope | Status |
| ---- | ----- | ------ |
| T1: Migration + model `ImportFormat` (base) | 1 model + 1 migration, campos condicionais coesos | ✅ Granular |
| T2: Validações de regex do `ImportFormat` | mesmo model do T1, 4 validações coesas (grupos nomeados) | ✅ Granular |
| T3: `DefaultImportFormats` | 1 service + wiring de 1 linha em `UserRegistration` | ✅ Granular |
| T4: `ImportFormatsController` | 1 controller + views do mesmo recurso | ✅ Granular |
| T5: `accounts.import_format_id` e model `Account` | 1 migration + 1 model + seeds (mudança atômica, não dá pra separar sem quebrar o boot) | ✅ Granular (cadeia única, depende só de T1) |
| T6: `AccountsController` usa `import_format_id` | 1 controller + specs do mesmo recurso | ✅ Granular |
| T7: Registro + `FailureMessage` + `month_number` | 3 arquivos pequenos, mesma camada de suporte aos importadores | ✅ Granular (mesmo padrão do T4 de `imports/tasks.md`) |
| T8: `Importers::Csv` | 1 classe | ✅ Granular |
| T9: `Importers::Pdf` | 1 classe (cobre 2 formatos padrão pela mesma lógica genérica — não dá pra separar sem duplicar a classe) | ✅ Granular (cadeia única) |
| T10: Limite de tempo + `Imports::Process` | 1 initializer + 1 service (mudança atômica: o rescue novo só faz sentido com o initializer) | ✅ Granular (cadeia única) |
| T11: `ImportFormats::Preview` + ação | 1 service + 1 ação no controller existente | ✅ Granular |

---

## Diagram-Definition Cross-Check

| Task | Depends On (task body) | Diagram Shows | Status |
| ---- | ------------------------ | --------------- | ------ |
| T1 | None | (nenhuma seta chega em T1) | ✅ Match |
| T2 | T1 | T1 → T2 | ✅ Match |
| T3 | T1, T2 | T1 → T3, T2 → T3 | ✅ Match |
| T4 | T1, T2 | T1 → T4, T2 → T4 | ✅ Match |
| T5 | T1 | T1 → T5 | ✅ Match |
| T6 | T5 | T5 → T6 | ✅ Match |
| T7 | T1 | T1 → T7 | ✅ Match |
| T8 | T3, T7 | T3 → T8, T7 → T8 | ✅ Match |
| T9 | T3, T7 | T3 → T9, T7 → T9 | ✅ Match |
| T10 | T6, T9 | T6 → T10, T9 → T10 | ✅ Match |
| T11 | T9, T10 | T9 → T11, T10 → T11 | ✅ Match |

---

## Test Co-location Validation

| Task | Code Layer Created/Modified | Matrix Requires | Task Says | Status |
| ---- | ----------------------------- | ------------------ | ------------ | ------ |
| T1: `ImportFormat` (base) | Model | unit | unit | ✅ OK |
| T2: validações de regex | Model | unit | unit | ✅ OK |
| T3: `DefaultImportFormats` | Service | unit | unit | ✅ OK |
| T4: `ImportFormatsController` | Controller | integration | integration | ✅ OK |
| T5: `Account` + migration | Model + migration | unit / none | unit | ✅ OK |
| T6: `AccountsController` | Controller | integration | integration | ✅ OK |
| T7: registro + `FailureMessage` + `month_number` | Service (puro) | unit | unit | ✅ OK |
| T8: `Importers::Csv` | Service (parser) | unit | unit | ✅ OK |
| T9: `Importers::Pdf` | Service (parser) | unit | unit | ✅ OK |
| T10: `Imports::Process` + initializer | Service + initializer | unit / none | unit | ✅ OK |
| T11: `ImportFormats::Preview` + controller | Service + Controller | unit + integration (maior exigência) | integration (cobre os dois nos Done when) | ✅ OK |

---

## Tips

- **Phases are ordered** - Each phase completes before the next; tasks run in order within a phase
- **Reuses = Token saver** - Always reference existing code
- **Paridade é o critério de aceite dos T8/T9** - copiar os valores esperados das specs antigas antes de apagá-las
- **One commit per task** - mensagens acima já no formato Conventional Commits
