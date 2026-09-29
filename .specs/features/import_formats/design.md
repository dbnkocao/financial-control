# Import Formats Design

**Spec**: `.specs/features/import_formats/spec.md`
**Status**: Draft

Abordagem confirmada por Daniel em 2026-09-28: `ImportFormat` é um registro (regex + colunas + vocabulário fechado de opções), não um pipeline de regras executável. `Importers::Csv` e `Importers::Pdf` substituem `Importers::NubankChecking`, `NubankCard` e `XpCard`; `Importers.for(import_format)` despacha por `file_type` em vez de por `kind`. Sem migração de dados: o sistema não está em produção (decisão de Daniel), então a troca de `accounts.kind` por `accounts.import_format_id` é uma migração de schema direta, sem backfill.

Restrições ativas: AD-001 (centavos com sinal), AD-002 (mês de referência), AD-003 (tudo ou nada, deduplicação), AD-005 (404 fora do usuário), AD-006 (Solid Queue, Hotwire), AD-007 (stack), AD-008 (`pdftotext`), AD-010 (Tailwind/`field_tag`). **AD-004 (importador por `kind`) é substituída por `AD-012`** (ver `.specs/STATE.md`): o importador passa a ser escolhido pelo `file_type` do `ImportFormat` da `Account`, não por um enum fixo em código.

---

## Architecture Overview

`ImportFormatsController` é CRUD comum (como `AccountsController`/`CategoriesController`) mais a ação `preview`, síncrona. `AccountsController` troca `kind` por `import_format_id`. `Imports::Process` muda em dois pontos: o importador vem de `Importers.for(account.import_format)`, e um novo `rescue Regexp::TimeoutError` cobre padrão que estourou o limite de tempo. `Importers::Csv`/`Importers::Pdf` são interpretadores genéricos guiados pelos campos do `ImportFormat` — nenhum dos dois conhece Nubank ou XP por nome.

```mermaid
graph TD
    B[Browser] -->|CRUD + preview| FC[ImportFormatsController]
    FC -->|Current.user.import_formats| IFDB[(import_formats)]
    B -->|POST /accounts| AC[AccountsController]
    AC -->|import_format_id| IFDB
    B -->|POST /imports| IC[ImportsController]
    IC --> J[ImportJob]
    J --> P[Imports::Process]
    FC -->|preview síncrona| PV[ImportFormats::Preview]
    P -->|Importers.for account.import_format| REG{Importers}
    PV -->|Importers.for import_format| REG
    REG -->|file_type csv| CSV[Importers::Csv]
    REG -->|file_type pdf| PDF[Importers::Pdf]
    PDF --> PT[PdfText]
    CSV --> R[Importers::Result]
    PDF --> R
    P -->|category_id_for| M[CategoryMatcher]
    P -->|insert_all + completed/failed| TXDB[(imports / transactions)]
```

```mermaid
erDiagram
  User ||--o{ ImportFormat : owns
  User ||--o{ Account : owns
  ImportFormat ||--o{ Account : "reads files for"
  Account ||--o{ Import : receives
  Import ||--o{ Transaction : creates
```

```mermaid
sequenceDiagram
    participant J as ImportJob
    participant P as Imports::Process
    participant I as Importers::Csv/Pdf
    participant DB
    J->>P: call(import)
    P->>DB: status processing + broadcast
    P->>I: call(file_path)
    alt UnrecognizedFile / UnreadableLine
        I-->>P: raise
        P->>DB: mark_failed(message) + broadcast
    else Regexp::TimeoutError
        I-->>P: raise (regex do ImportFormat estourou 2s)
        P->>DB: mark_failed("Padrão do formato demorou demais para ler o arquivo") + broadcast
    else Result
        I-->>P: rows, due_on, totais
        P->>DB: BEGIN … insert_all … complete/mark_failed … COMMIT
        P->>DB: broadcast
    end
```

---

## Code Reuse Analysis

### Existing Components to Leverage

| Component | Location | How to Use |
| --------- | -------- | ---------- |
| `Current.user`, `Authentication` concern | `app/models/current.rb`, `app/controllers/concerns/authentication.rb` | escopo de `ImportFormat` (AD-005), igual às demais slices |
| `field_tag`/`_field.html.erb` (AD-010) | `app/helpers/components_helper.rb`, `app/views/components/_field.html.erb` | formulário do `ImportFormat`; `type: :text_area` pros campos de regex |
| `Imports::Process`, `ImportJob`, `Import` | `app/services/imports/process.rb`, `app/jobs/import_job.rb`, `app/models/import.rb` | orquestração, transação, deduplicação e transições de status — **inalterados**, exceto o novo `rescue Regexp::TimeoutError` em `Process` |
| `Importers::Result`, `Importers::Row` | `app/services/importers/result.rb`, `app/services/importers/row.rb` | saída normalizada — **inalterada** |
| `Importers::Format` | `app/services/importers/format.rb` | `cents_from_br`, `cents_from_decimal`, `month_from_pt`, `reference_month` — reusados; ganha um método novo, `month_number` (abaixo) |
| `PdfText` | `app/services/pdf_text.rb` | extração de texto — **inalterada** |
| `CategoryMatcher` | `app/services/category_matcher.rb` | categorização na importação — **inalterada** |
| `DefaultCategories` + `UserRegistration` | `app/services/default_categories.rb`, `app/services/user_registration.rb` | padrão pra `DefaultImportFormats`: mesmo shape, chamado na mesma transação |
| `spec/fixtures/files/*` | `nubank_checking.csv`, `nubank_card.pdf`, `xp_card.pdf` | critério de paridade; specs de `Importers::Csv`/`Pdf` reusam esses fixtures e os valores hoje esperados em `spec/services/importers/*_spec.rb` |

### Integration Points

| System | Integration Method |
| ------ | ------------------- |
| `accounts` | `Account belongs_to :import_format`; `kind` e `Account.kinds` saem do model; formulário troca o `select` de `kind_options` pelo de `Current.user.import_formats.ordered` |
| `imports` | `Imports::Process#initialize` troca `Importers.for(import.account.kind)` por `Importers.for(import.account.import_format)`; mensagens de "arquivo não reconhecido" usam `import_format.name` no lugar de `account.kind_label` |
| `authentication` (`UserRegistration`) | ganha uma chamada a `DefaultImportFormats.new.create_for(user)`, na mesma transação de `DefaultCategories` |
| `db/seeds.rb` | troca `kind:` por `import_format:` na criação das 3 contas demo |

---

## Components

### ImportFormat (model)

- **Purpose**: descreve um formato de importação (CSV ou PDF) e valida seus padrões antes de qualquer arquivo ser lido.
- **Location**: `app/models/import_format.rb`
- **Interfaces**:
  - `belongs_to :user`; `has_many :accounts, dependent: :restrict_with_error`
  - `enum :file_type, { csv: "csv", pdf: "pdf" }, validate: true`
  - `enum :amount_format, { decimal_point: "decimal_point", decimal_comma: "decimal_comma" }, validate: true`
  - `enum :sign, { as_is: "as_is", negate: "negate" }, validate: true`
  - `validates :name, presence: true, uniqueness: { scope: :user_id, case_sensitive: false }` (mesmo padrão de `Account`/`Category`)
  - `before_validation :blank_fields_for_other_file_type` — normalização: zera os campos exclusivos do `file_type` que não é o escolhido (FMT-09)
  - `validate :required_fields_present` — presença condicional por `file_type` (`csv_header`/`date_column`/`amount_column`/`description_column` pro `csv`; `candidate_pattern`/`line_pattern` pro `pdf`) (FMT-03/04)
  - `validate :patterns_compile` — cada campo de padrão não vazio vira `Regexp.new(valor)`; `RegexpError` → erro no campo com `e.message` (FMT-05)
  - `validate :line_pattern_has_required_groups` — só roda se `line_pattern` compilou; grupos obrigatórios: `description`, `amount`, e (`date` OU `day`+`month`) (FMT-06)
  - `validate :due_date_pattern_has_required_groups` — só roda se `due_date_pattern` presente e compilou; grupos obrigatórios: `day`, `month`, `year` (FMT-08)
  - `validate :due_date_pattern_required_when_line_lacks_year` — se `line_pattern` usa `day`+`month` (sem `date`) e `due_date_pattern` está em branco → erro no campo `due_date_pattern` (FMT-07)
  - `scope :ordered, -> { order(Arel.sql("lower(name)")) }`
  - `def missing_groups_message(missing) = "O padrão d[a|e vencimento] precisa #{missing.one? ? "do grupo" : "dos grupos"} #{missing.to_sentence}"` (helper privado reusado pelas duas validações de grupo)
- **Dependencies**: -
- **Reuses**: mesmo padrão de validação de `Account`/`Category` (uniqueness scoped, enum com `validate: true`)

### DefaultImportFormats

- **Purpose**: cria os 3 formatos padrão (Conta Nubank, Cartão Nubank, Cartão XP) pra um usuário novo.
- **Location**: `app/services/default_import_formats.rb`
- **Interfaces**: `create_for(user)` — 3 `user.import_formats.create!(...)` com os valores fixos das AC 2-4 de "Padrões no cadastro"
- **Dependencies**: `ImportFormat`
- **Reuses**: mesmo shape de `DefaultCategories#create_for`; chamado por `UserRegistration#save` na mesma transação

### Importers (registro)

- **Purpose**: escolher o interpretador pelo `file_type` do `ImportFormat` (substitui AD-004).
- **Location**: `app/services/importers.rb`
- **Interfaces**: `Importers.for(import_format) → Importers::Csv.new(import_format) | Importers::Pdf.new(import_format, pdf_text: PdfText)`; mantém `Importers::Error`, `Importers::UnrecognizedFile`, `Importers::UnreadableLine` como estão
- **Dependencies**: -

### Importers::Csv

- **Purpose**: interpreta um CSV genérico guiado pelas colunas do `ImportFormat` (substitui `Importers::NubankChecking`).
- **Location**: `app/services/importers/csv.rb`
- **Interfaces**: `initialize(import_format)`; `call(path) → Result` com `statement_due_on: nil`, totais `nil`
- **Rules**:
  - `CSV.read(path, encoding: "bom|utf-8", headers: true)`; `table.headers != import_format.csv_header.split(",")` → `UnrecognizedFile` (FMT-24)
  - por linha: `date_column`/`amount_column`/`description_column` em branco, ou `Date.strptime(data, import_format.date_format)` inválida → `UnreadableLine(line_number:, text: line.to_csv.chomp)` (FMT-25)
  - `external_id` = `row[identifier_column]` se `identifier_column` presente, senão `nil` (FMT-26)
  - `amount_cents`: interpreta `amount_column` com `amount_format` (`decimal_point` → `Format.cents_from_decimal`, `decimal_comma` → `Format.cents_from_br`), depois aplica `sign` (`negate` inverte, `as_is` mantém) (FMT-27)
  - `reference_month` via `Importers::Format.reference_month` (inalterado)
- **Dependencies**: `Importers::Format`

### Importers::Pdf

- **Purpose**: interpreta um PDF de texto genérico guiado pelos padrões do `ImportFormat` (substitui `Importers::NubankCard` e `Importers::XpCard`).
- **Location**: `app/services/importers/pdf.rb`
- **Interfaces**: `initialize(import_format, pdf_text: PdfText)`; `call(path) → Result`
- **Rules**:
  - `identification_text` presente e ausente no texto → `UnrecognizedFile` (FMT-28)
  - `due_date_pattern` presente: primeira ocorrência no texto inteiro (`Regexp.new(pattern, Regexp::MULTILINE)`); sem match → `UnrecognizedFile`; com match, `statement_due_on` = `Date.new(year, Format.month_number(month), day.to_i)` (FMT-29/30)
  - `section_pattern` presente: primeira linha que casa vira o início; sem match → `UnrecognizedFile`; linhas antes dela são ignoradas; sem `section_pattern`, usa todas as linhas (FMT-31)
  - linha casa `candidate_pattern` mas não `line_pattern`, ou data inválida → `UnreadableLine` (FMT-32)
  - grupo `date` → `Date.strptime(valor, import_format.date_format)`; grupos `day`+`month` → `Date.new(due_on.year, Format.month_number(month), day.to_i)`, ano anterior se o resultado for depois de `due_on` (regra hoje só do Nubank, generalizada) (FMT-29 nota/FMT-33)
  - `amount_cents`: interpreta `amount` com `amount_format`, aplica `sign`; se o padrão tem grupo `credit` e ele casou nessa linha, valor final positivo independente de `sign` (FMT-35)
  - `printed_total_cents`: primeira ocorrência de `printed_total_pattern` no texto (grupo `amount`), se configurado
  - `parsed_total_cents`: soma das linhas negativas (compras) cuja descrição não começa por `total_excluded_prefix` (quando configurado), com sinal invertido (FMT-36)
  - `reference_month` via `Importers::Format.reference_month` (inalterado, FMT-37)
- **Dependencies**: `PdfText`, `Importers::Format`

### Importers::Format (alteração)

- **Purpose**: ganha `month_number`, usado tanto por `due_date_pattern` quanto por `line_pattern` quando o mês vem como grupo `month` solto.
- **Location**: `app/services/importers/format.rb`
- **Interfaces**: `self.month_number(text) → Integer` — número de 1-2 dígitos vira `Integer(text)`; senão, `month_from_pt(text)`
- **Dependencies**: -
- **Reuses**: `MONTHS`, `month_from_pt` (existentes, inalterados)

### Importers::FailureMessage

- **Purpose**: única fonte do texto de erro por classe de falha, usada tanto pelo `Import` real quanto pela prévia — sem isso a mensagem duplicaria em dois lugares e divergiria com o tempo.
- **Location**: `app/services/importers/failure_message.rb`
- **Interfaces**: `self.for(error, format_name:) → String` — `UnrecognizedFile` → "Arquivo não reconhecido como \#{format_name}"; `UnreadableLine` → "Linha \#{n} não pôde ser lida: \#{texto até 80 caracteres}"; `Regexp::TimeoutError` → "Padrão do formato demorou demais para ler o arquivo"
- **Dependencies**: -
- **Reuses**: chamado por `Imports::Process` e por `ImportFormats::Preview`

### Imports::Process (alteração)

- **Purpose**: inalterado no essencial (orquestração, transação, deduplicação); ganha o importador vindo do `ImportFormat` e o rescue de timeout.
- **Location**: `app/services/imports/process.rb`
- **Interfaces**:
  - `initialize(import, importer: Importers.for(import.account.import_format), matcher: CategoryMatcher.for(import.account.user))`
  - `rescue Importers::UnrecognizedFile, Importers::UnreadableLine, Regexp::TimeoutError => error` → `import.mark_failed(Importers::FailureMessage.for(error, format_name: import.account.import_format.name))`
- **Dependencies**: inalterado
- **Reuses**: transação, `insert_all` com `ON CONFLICT DO NOTHING`, broadcast — tudo igual à slice imports

### ImportFormats::Preview

- **Purpose**: roda o mesmo interpretador do job, sem gravar nada (Key decision 6).
- **Location**: `app/services/import_formats/preview.rb`
- **Interfaces**:
  - `Result = Data.define(:rows, :statement_due_on, :printed_total_cents, :parsed_total_cents, :mismatch_cents, :error)`
  - `initialize(import_format, importer: Importers.for(import_format))`
  - `call(uploaded_file) → Result` — valida extensão/tamanho (mesmas regras de `Import`, IMP-03/04/05), grava o upload num `Tempfile`, chama `importer.call(tempfile.path)`, devolve `Result` com `error: nil`
  - `rescue Importers::UnrecognizedFile, Importers::UnreadableLine, Regexp::TimeoutError => error` → `Result` com `rows: []` e `error: Importers::FailureMessage.for(error, format_name: import_format.name)`
- **Dependencies**: `Importers`, `Importers::FailureMessage`
- **Reuses**: mesma validação de upload de `Import#file_extension_and_size`, extraída pro nível de parâmetro (arquivo ainda não é um `ActiveStorage::Attached`)

### ImportFormatsController

- **Purpose**: CRUD do `ImportFormat` mais a ação de prévia.
- **Location**: `app/controllers/import_formats_controller.rb`, views em `app/views/import_formats/`
- **Interfaces**:
  - `index` — `Current.user.import_formats.ordered`
  - `new`/`create` — `Current.user.import_formats.new(import_format_params)`; válido → 302 `/import_formats` (FMT-01); inválido → 422 (FMT-02 a FMT-08)
  - `edit`/`update` — mesmas validações (FMT-11)
  - `destroy` — `@import_format.accounts.any?` → redirect 303 com "Formato usado por N contas" (FMT-12); senão apaga e 303 (FMT-13)
  - `preview` — `ImportFormats::Preview.new(@import_format).call(params[:file])`; renderiza a mesma view com 200 (sucesso) ou 422 (erro) (FMT-42/43)
  - `set_import_format` — `Current.user.import_formats.find(params[:id])`, 404 fora do usuário (FMT-14)
- **Dependencies**: `ImportFormat`, `ImportFormats::Preview`
- **Reuses**: padrão CRUD de `AccountsController`/`CategoriesController`

### Account (alteração)

- **Purpose**: troca `kind` (enum fixo) por `import_format_id` (referência a um registro do usuário).
- **Location**: `app/models/account.rb`
- **Interfaces**:
  - `belongs_to :import_format`; `attr_readonly :import_format_id` (mesma imutabilidade de `kind` hoje, Key decision 4)
  - remove `enum :kind`, `kind_options`, `kind_label_for`, `kind_label`
  - `def self.import_format_options(user) = user.import_formats.ordered.pluck(:name, :id)` — usado pelo formulário (FMT-38)
- **Dependencies**: `ImportFormat`
- **Reuses**: `attr_readonly` já usado pra `kind`

### AccountsController (alteração)

- **Purpose**: troca a busca de `import_format_id` no escopo do usuário — mesma convenção de `ImportsController#create` (`account_id`) e `CategoryRulesController` (`category_id`): FK de outro usuário é 404, não 422.
- **Location**: `app/controllers/accounts_controller.rb`
- **Interfaces**: `create` — `account.import_format = Current.user.import_formats.find(account_params[:import_format_id])` antes de `save`; `import_format_id` em branco cai na validação de presença do `belongs_to` (422, FMT-37); `import_format_id` de outro usuário ou inexistente levanta `RecordNotFound` (404, FMT-38); `new` carrega `Account.import_format_options(Current.user)`
- **Dependencies**: `ImportFormat`
- **Reuses**: padrão de `ImportsController#create` (`Current.user.accounts.find`)

---

## Data Models

Migrations desta feature (PostgreSQL, AD-007; bigint + FK reais, memória `rails-dev-exceptions`):

```ruby
create_table :import_formats do |t|
  t.references :user, null: false, foreign_key: true
  t.string :name, null: false
  t.string :file_type, null: false
  t.string :identification_text
  t.string :csv_header
  t.string :date_column
  t.string :amount_column
  t.string :description_column
  t.string :identifier_column
  t.text :due_date_pattern
  t.text :section_pattern
  t.text :candidate_pattern
  t.text :line_pattern
  t.string :date_format
  t.string :amount_format, null: false
  t.string :sign, null: false
  t.text :printed_total_pattern
  t.string :total_excluded_prefix
  t.timestamps
end
add_index :import_formats, "user_id, lower(name)", unique: true, name: "index_import_formats_on_user_id_and_lower_name"
```

```ruby
add_reference :accounts, :import_format, null: false, foreign_key: true
remove_column :accounts, :kind, :string, null: false
```

As duas migrations rodam nessa ordem (a segunda depende da tabela da primeira existir). Sem passo de backfill: o app não está em produção, então `accounts` e `import_formats` partem vazias depois de `db:reset` no ambiente de desenvolvimento — `db/seeds.rb` é atualizado na mesma tarefa pra criar as contas com `import_format:` em vez de `kind:`.

`date_format` fica **nulo** (ao contrário do que `.design/formatos-de-importacao.md` listava como "no"): só é obrigatório quando a data vem de um grupo `date` inteiro (CSV, ou PDF cujo `line_pattern` usa `date`); quando o `line_pattern` usa `day`+`month`, o ano vem do vencimento e o mês é interpretado por `Format.month_number`, sem precisar de `strptime`. Essa é a mesma correção já registrada no spec (Assumptions, `due_date_pattern`).

**Relationships**: `User has_many :import_formats, dependent: :destroy`; `ImportFormat has_many :accounts, dependent: :restrict_with_error` (Key decision 4 — nunca apaga um formato em uso); `Account belongs_to :import_format`.

---

## Error Handling Strategy

| Error Scenario | Handling | User Impact |
| --------------- | -------- | ------------ |
| Campo obrigatório do `file_type` em branco | `required_fields_present` | 422, erro no campo |
| Regex que não compila | `patterns_compile` rescata `RegexpError` | 422, mensagem do compilador no campo |
| Grupo nomeado obrigatório faltando (`line_pattern` ou `due_date_pattern`) | `line_pattern_has_required_groups` / `due_date_pattern_has_required_groups` | 422, "O padrão ... precisa do(s) grupo(s) ..." |
| `line_pattern` sem ano e sem `due_date_pattern` | `due_date_pattern_required_when_line_lacks_year` | 422, "Datas sem ano precisam do padrão de vencimento" |
| Apagar `ImportFormat` em uso | `accounts.any?` no controller | 303, "Formato usado por N contas" |
| `ImportFormat`/`Account` de outro usuário | `find` no escopo de `Current.user` | 404 |
| Arquivo não bate com o formato (cabeçalho, `identification_text`, `due_date_pattern`, `section_pattern`) | `Importers::UnrecognizedFile` → `Importers::FailureMessage` | "Arquivo não reconhecido como \<nome\>" |
| Linha candidata fora do `line_pattern`, ou data inválida | `Importers::UnreadableLine` → `Importers::FailureMessage` | "Linha N não pôde ser lida: ..." |
| Regex do `ImportFormat` estoura 2s | `Regexp::TimeoutError` → `Importers::FailureMessage` | "Padrão do formato demorou demais para ler o arquivo" |
| Tudo o mais herdado de `imports` (fatura repetida, `Identificador` repetido, erro inesperado) | inalterado (`imports/design.md`) | inalterado |

---

## Risks & Concerns

| Concern | Location (file:line) | Impact | Mitigation |
| ------- | --------------------- | ------ | ---------- |
| Regex escrita pelo usuário pode ser cara ou maliciosa | `app/models/import_format.rb` (a criar), `app/services/importers/pdf.rb` (a criar) | um `ImportFormat` ruim trava o `ImportJob` pra todo mundo | `Regexp.timeout = 2` global (Key decision 5); testado neste ambiente (Ruby 4.0.7): o match cache do Onigmo desde Ruby 3.2 já torna linear a maioria dos padrões clássicos de ReDoS (`(a+)+`, `(a\|aa)+`), então o timeout é a rede de segurança pro que sobra — padrões com backreference ou certos lookarounds, que `Regexp.linear_time?` não cobre (fonte: blog.saeloun.com/2022/08/09/ruby-introduces-regexp-timeout) |
| Generalizar `Importers::Pdf` pra cobrir 2 layouts pode introduzir uma regressão sutil num dos dois | `app/services/importers/pdf.rb` (a criar) | fatura Nubank ou XP passa a importar diferente do que importa hoje | paridade é a Key decision 2: as specs de `Importers::NubankCard`/`XpCard` viram as specs de `Importers::Pdf` com os dois formatos padrão, valores esperados inalterados |
| `date_format` opcional quebra a suposição de "sempre presente" do design original | `db/migrate/*_create_import_formats.rb` (a criar) | um formato novo mal configurado (grupo `date` sem `date_format`) falha silenciosamente | validação `required_fields_present` cobre isso: `date_format` obrigatório quando o `file_type` é `csv` ou quando `line_pattern` usa grupo `date` |
| `import_formats.name` duplicado por corrida (dois requests simultâneos) | `app/models/import_format.rb` (a criar) | dois formatos com o mesmo nome | validação de unicidade não é suficiente sozinha; aceito como no resto do projeto (`Account`/`Category` têm a mesma lacuna, sem índice único no banco) |
| `db/seeds.rb` e specs de `Account`/`Import` existentes quebram ao remover `kind` | `db/seeds.rb`, `spec/factories/accounts.rb`, `spec/requests/accounts_spec.rb`, `spec/services/imports/process_spec.rb` | suíte inteira vermelha até a migração terminar | ordem das tasks: `ImportFormat` → `Importers` → `Account`/seeds/factories na mesma task que remove `kind`, todos os specs que citam `kind` atualizados juntos |

---

## Tech Decisions (only non-obvious ones)

| Decision | Choice | Rationale |
| -------- | ------ | --------- |
| Vencimento sempre `day`+`month`+`year`, nunca um grupo `date` único | `due_date_pattern` | evita precisar de um `due_date_format` a mais; o mês aceita número ou abreviação pt via `Format.month_number` |
| Sinal final = `amount_format` → `sign` → override por `credit` | `Importers::Pdf#amount_cents_for` | reproduz os 3 importadores de hoje exatamente (Conta Nubank `as_is` sem `credit`; Cartão Nubank `negate` + `credit`; Cartão XP `negate` com sinal já embutido no texto) sem um quarto caso especial |
| `Importers::FailureMessage` extraído em módulo próprio | novo arquivo, não inline em `Process`/`Preview` | a mensagem de cada classe de erro é conhecida uma vez só; sem isso, `Import` real e prévia divergiriam com o tempo |
| Migração sem backfill | `db:reset` no desenvolvimento | decisão de Daniel (2026-09-28): sistema não está em produção; simplifica a migração de `accounts` pra duas linhas (`add_reference` + `remove_column`) |
| `ImportFormat#accounts` com `dependent: :restrict_with_error` | em vez de checar manualmente no controller | mesmo mecanismo que Rails já oferece pra "não apagar se tem filho"; a mensagem “Formato usado por N contas” vem do controller lendo `@import_format.accounts.count` antes da tentativa |
