# Imports Design

**Spec**: `.specs/features/imports/spec.md`
**Status**: Draft

Abordagem escolhida por Daniel em 2026-09-24: job → service → parser puro, PDF extraído por `pdftotext -layout`. Alternativas descartadas: gem `pdf-reader` (layout não testado com as amostras, risco para o prazo) e lógica no model/job (fere SRP).

Restrições ativas: AD-001 (centavos com sinal), AD-002 (mês de referência), AD-003 (tudo ou nada, deduplicação), AD-004 (importador por `kind`), AD-005 (404 fora do usuário), AD-006 (Solid Queue, Hotwire), AD-007 (stack), AD-008 (`pdftotext`).

---

## Architecture Overview

O controller só valida o upload e enfileira. O job delega ao `Imports::Process`, que é o único lugar que muda status e grava transações. O importador não conhece banco de dados: recebe um caminho de arquivo e devolve um `Importers::Result` ou levanta um erro de domínio.

```mermaid
graph TD
    B[Browser] -->|POST /imports| C[ImportsController]
    C -->|Current.user.accounts.find| A[(accounts)]
    C -->|Import pending + file| DB[(imports / Active Storage)]
    C -->|perform_later| J[ImportJob - Solid Queue]
    J --> P[Imports::Process]
    P -->|Importers.for kind| I{Importer}
    I --> NC[Importers::NubankChecking - CSV]
    I --> NK[Importers::NubankCard - PDF]
    I --> XP[Importers::XpCard - PDF]
    NK --> T[PdfText - pdftotext -layout]
    XP --> T
    NC & NK & XP --> R[Importers::Result]
    P -->|category_id_for| M[CategoryMatcher]
    P -->|insert_all + completed/failed| DB
    P -->|broadcast_replace_to| S[Turbo Stream via Solid Cable]
    S --> B
```

```mermaid
sequenceDiagram
    participant J as ImportJob
    participant P as Imports::Process
    participant I as Importer
    participant DB
    J->>P: call(import)
    P->>DB: status processing + broadcast
    P->>I: call(file_path)
    alt UnrecognizedFile / UnreadableLine
        I-->>P: raise
        P->>DB: failed(message) + broadcast
    else Result
        I-->>P: rows, due_on, totals
        P->>DB: BEGIN
        alt fatura com mesmo vencimento já completed
            P->>DB: ROLLBACK
            P->>DB: failed "já importada" + broadcast
        else
            P->>DB: insert_all ON CONFLICT (account_id, external_id) DO NOTHING
            P->>DB: completed + counts + total_mismatch_cents
            P->>DB: COMMIT
            P->>DB: broadcast
        end
    end
```

---

## Code Reuse Analysis

### Existing Components to Leverage

| Component | Location | How to Use |
| --------- | -------- | ---------- |
| `Current.user`, `Authentication` concern | `app/models/current.rb`, `app/controllers/concerns/authentication.rb` (slice authentication) | escopo de toda consulta (AD-005) |
| `Account#kind` e rótulos | `app/models/account.rb` (slice accounts) | escolhe o importador; rótulo na mensagem de arquivo não reconhecido |
| `CategoryRule` | `app/models/category_rule.rb` (slice categories) | regras carregadas uma vez por `Import` |
| Active Storage, Solid Queue, Solid Cable, turbo-rails | defaults do Rails 8.1 | arquivo, job, broadcast |

Repositório ainda sem código Rails: não há padrão local a seguir além das slices anteriores.

### Integration Points

| System | Integration Method |
| ------ | ------------------ |
| `accounts` | `Account has_many :imports, dependent: :destroy` e `has_many :transactions`; fecha ACCT-10 |
| `categories` | `Category has_many :transactions`; o destroy da categoria zera `category_id` e `category_source` com `update_all` (CAT-09) |
| categorization | `CategoryMatcher` é o mesmo objeto usado ao criar regra (CATZ-11, CATZ-22) |
| reports | lê `transactions.reference_month` e `amount_cents`; índice em `reference_month` |
| Sistema operacional | `pdftotext` (poppler-utils) chamado por `Open3.capture3` |

---

## Components

### ImportsController

- **Purpose**: HTTP de upload, listagem, detalhe e exclusão.
- **Location**: `app/controllers/imports_controller.rb`, views em `app/views/imports/`
- **Interfaces**:
  - `index` - `Current.user.imports.includes(:account).order(created_at: :desc)`
  - `new` - sem contas → chamada "Cadastre uma conta antes de importar" (IMP-01)
  - `create` - `Current.user.accounts.find(params[:import][:account_id])` (404, IMP-06); `account.imports.new(file:)`; inválido → 422; válido → `ImportJob.perform_later(import)` e 302 `/imports/:id` (IMP-02)
  - `show` - `turbo_stream_from @import`; partial `imports/_import` com status, contagens, mensagem e diferença
  - `destroy` - `@import.deletable?` senão redirect com "Aguarde o processamento terminar" (IMP-40)
- **Dependencies**: `Import`, `ImportJob`
- **Reuses**: padrão CRUD das slices accounts/categories

### Import (model)

- **Purpose**: estado do import e validação do arquivo.
- **Location**: `app/models/import.rb`
- **Interfaces**:
  - `enum :status, %w[pending processing completed failed].index_by(&:itself), default: "pending"`
  - `has_one_attached :file`; `has_many :transactions, dependent: :delete_all`; `belongs_to :account`
  - `validate :file_must_be_csv_or_pdf_up_to_5mb` - mensagens "Envie um arquivo .csv ou .pdf", "Arquivo maior que 5 MB", obrigatório (IMP-03/04/05)
  - `deletable?` → `completed? || failed?`
  - `start!`, `complete!(imported:, skipped:, mismatch_cents:)`, `fail!(message)` - únicos caminhos de status; `start!` exige `pending?`, os outros exigem `processing?`, senão `Import::InvalidTransition` (IMP-14)
- **Dependencies**: Active Storage
- **Reuses**: -

### ImportJob

- **Purpose**: roda o processamento fora da requisição.
- **Location**: `app/jobs/import_job.rb`
- **Interfaces**: `perform(import)` → `Imports::Process.new(import).call`; `discard_on ActiveJob::DeserializationError` (import apagado antes de rodar)
- **Dependencies**: Solid Queue
- **Reuses**: -

### Imports::Process

- **Purpose**: único lugar que transforma um `Result` em transações gravadas e status final.
- **Location**: `app/services/imports/process.rb`
- **Interfaces**:
  - `initialize(import, importer: Importers.for(import.account.kind), matcher: CategoryMatcher.for(import.account.user))`
  - `call` → `import.start!` + broadcast; `import.file.open { |f| importer.call(f.path) }`; `persist(result)`; broadcast
  - `persist(result)` dentro de `ActiveRecord::Base.transaction`:
    1. se `result.statement_due_on` e já existe `completed` na conta com o mesmo vencimento → `fail!("Fatura com vencimento em dd/mm/aaaa já importada")` (IMP-27)
    2. monta hashes (`account_id`, `import_id`, `occurred_on`, `reference_month`, `description`, `amount_cents`, `external_id`, `category_id`, `category_source`); categoria por `matcher.category_id_for(description)` (IMP-31/32/33)
    3. `Transaction.insert_all(hashes, unique_by: %i[account_id external_id], returning: %w[id])`; `skipped = hashes.size - inserted.length` (IMP-24, IMP-45)
    4. `complete!(imported:, skipped:, mismatch_cents: result.mismatch_cents)`
  - rescue `Importers::UnrecognizedFile` → `fail!("Arquivo não reconhecido como #{account.kind_label}")` (IMP-10)
  - rescue `Importers::UnreadableLine => e` → `fail!("Linha #{e.line_number} não pôde ser lida: #{e.text.truncate(80)}")` (IMP-11)
  - rescue `ActiveRecord::RecordNotUnique` no `complete!` (corrida do índice parcial) → `fail!` "já importada" (IMP-30)
  - rescue `StandardError => e` → `Rails.logger.error("[Import #{import.id}] #{e.class}: #{e.message}")` + `fail!("Erro inesperado ao processar o arquivo")` (IMP-12)
- **Dependencies**: `Import`, `Transaction`, importer, `CategoryMatcher`, `Turbo::StreamsChannel`
- **Reuses**: -
- **Broadcast**: `Turbo::StreamsChannel.broadcast_replace_to(import, target: dom_id(import), partial: "imports/import", locals: { import: })`, chamado explicitamente pelo service após cada mudança de status (sem callback no model, conforme os princípios do projeto) (IMP-08)

### Importers (registro)

- **Purpose**: mapear `Account#kind` → classe do importador (AD-004).
- **Location**: `app/services/importers.rb`
- **Interfaces**: `Importers.for(kind) → importer` usando `BY_KIND = { "nubank_checking" => NubankChecking, "nubank_card" => NubankCard, "xp_card" => XpCard }`; erros `Importers::UnrecognizedFile`, `Importers::UnreadableLine(line_number:, text:)`
- **Dependencies**: -
- **Reuses**: -

### Importers::Row e Importers::Result

- **Purpose**: saída normalizada comum a todos os importadores (AD-004).
- **Location**: `app/services/importers/row.rb`, `app/services/importers/result.rb`
- **Interfaces**:
  - `Row = Data.define(:occurred_on, :description, :amount_cents, :reference_month, :external_id)`
  - `Result = Data.define(:rows, :statement_due_on, :printed_total_cents, :parsed_total_cents)`; `mismatch_cents` → `nil` se algum total é nil ou são iguais, senão `printed - parsed`
- **Dependencies**: -

### Importers::Format

- **Purpose**: conhecimento compartilhado pelos 3 parsers: número brasileiro → centavos, mês PT → número, regra do mês de referência (AD-002).
- **Location**: `app/services/importers/format.rb`
- **Interfaces**:
  - `cents_from_br("1.234,56") → 123456`; `cents_from_decimal("-65.00") → -6500` (via `BigDecimal`, nunca `Float`)
  - `month_from_pt("SET") → 9`
  - `reference_month(occurred_on:, description:, statement_due_on: nil) → Date` - `description =~ /parcela \d+\/\d+/i && statement_due_on` → dia 1 do vencimento; senão dia 1 de `occurred_on` (IMP-18/19)
- **Dependencies**: -

### Importers::NubankChecking

- **Purpose**: CSV da conta Nubank → linhas.
- **Location**: `app/services/importers/nubank_checking.rb`
- **Interfaces**: `call(path) → Result` com `statement_due_on: nil`, totais nil
- **Rules**:
  - `CSV.read(path, encoding: "bom|utf-8", headers: true)`; cabeçalho diferente de `Data,Valor,Identificador,Descrição` → `UnrecognizedFile` (IMP-43); arquivo sem ser CSV válido → `UnrecognizedFile`
  - `Data` `dd/mm/aaaa`, `Valor` com ponto decimal e sinal já na convenção (IMP-15), `Identificador` → `external_id`
  - campo inválido → `UnreadableLine(line_number: n + 1, text: linha crua)` (n + 1 conta o cabeçalho)
- **Dependencies**: `Importers::Format`

### Importers::NubankCard

- **Purpose**: texto da fatura Nubank → linhas.
- **Location**: `app/services/importers/nubank_card.rb`
- **Interfaces**: `initialize(pdf_text: PdfText)`; `call(path) → Result`
- **Rules** (lidas na amostra de 2026-09):
  - reconhece por `Data de vencimento: DD MMM AAAA` + cabeçalho `TRANSAÇÕES`; falta de um dos dois → `UnrecognizedFile` (IMP-44)
  - só analisa linhas depois de `TRANSAÇÕES`; candidata = linha começando com `DD MMM` seguida de texto; formato `DD MMM  [•••• NNNN]  descrição  [−]R$ 1.234,56`; candidata fora do formato → `UnreadableLine`
  - sinal: `−R$` (U+2212) é crédito ou pagamento → positivo; sem sinal → negativo (IMP-16/17)
  - ano: o do vencimento; se a data montada for posterior ao vencimento, ano − 1 (IMP-21)
  - total impresso: `Total de compras de todos os cartões ... R$ X`; total interpretado: soma das linhas sem sinal cuja descrição não começa com `IOF` (conferido na amostra real de 2026-09: os totais bateram)
- **Dependencies**: `PdfText`, `Importers::Format`

### Importers::XpCard

- **Purpose**: texto da fatura XP → linhas.
- **Location**: `app/services/importers/xp_card.rb`
- **Interfaces**: `initialize(pdf_text: PdfText)`; `call(path) → Result`
- **Rules** (lidas na amostra de 2026-09):
  - reconhece por `Cartão XP` + `Vencimento` seguido, na linha de baixo, de `dd/mm/aaaa`; falta → `UnrecognizedFile`
  - candidata = linha começando com `dd/mm/aa ` (ano de 2 dígitos); formato `dd/mm/aa  descrição  [-]1.234,56  [US$]`; candidata fora do formato → `UnreadableLine`; linhas `Subtotal` e cabeçalhos por portador são ignorados por não serem candidatas
  - sinal: valor da fatura invertido (`47,30` → `-4730`; `-3.915,60` → `+391560`) (IMP-16/17)
  - `occurred_on` = data impressa (parcela mantém a data da compra original, IMP-20)
  - total impresso: `Despesas até a emissão desta fatura X`; total interpretado: soma dos valores positivos da fatura (conferido na amostra real de 2026-09: os totais bateram)
- **Dependencies**: `PdfText`, `Importers::Format`

### PdfText

- **Purpose**: único ponto que chama o binário `pdftotext` (AD-008).
- **Location**: `app/services/pdf_text.rb`
- **Interfaces**: `PdfText.call(path) → String` via `Open3.capture3("pdftotext", "-layout", path, "-")`; status não zero → `Importers::UnrecognizedFile` (PDF inválido ou protegido); `Errno::ENOENT` (binário ausente) propaga e vira "Erro inesperado" no `Process`
- **Dependencies**: poppler-utils

### CategoryMatcher

- **Purpose**: escolher a categoria de uma descrição a partir das regras do usuário (Key decision 6).
- **Location**: `app/services/category_matcher.rb`
- **Interfaces**:
  - `CategoryMatcher.for(user)` → `new(user.category_rules.order(:id).to_a)`
  - `category_id_for(description) → Integer | nil` - regras que casam por `description.downcase.include?(pattern.downcase)`; vence o maior `pattern.length`, empate pelo menor `id`
- **Dependencies**: `CategoryRule`
- **Reuses**: usado de novo pela slice categorization ao criar regra

---

## Data Models

Migrations desta slice (PostgreSQL, AD-007):

```ruby
create_table :imports do |t|
  t.references :account, null: false, foreign_key: true
  t.string :status, null: false, default: "pending"
  t.date :statement_due_on
  t.integer :imported_count, null: false, default: 0
  t.integer :skipped_count, null: false, default: 0
  t.bigint :total_mismatch_cents
  t.string :error_message
  t.timestamps
end
add_index :imports, %i[account_id statement_due_on], unique: true,
          where: "status = 'completed'", name: "index_imports_one_completed_statement"

create_table :transactions do |t|
  t.references :account, null: false, foreign_key: true
  t.references :import, null: false, foreign_key: true
  t.references :category, foreign_key: true
  t.string :category_source
  t.date :occurred_on, null: false
  t.date :reference_month, null: false, index: true
  t.string :description, null: false
  t.bigint :amount_cents, null: false
  t.string :external_id
  t.timestamps
end
add_index :transactions, %i[account_id external_id], unique: true
```

Índice único simples (não parcial) em `(account_id, external_id)`: o PostgreSQL trata `NULL` como distintos, então linhas de fatura sem `external_id` não colidem, e `insert_all(unique_by: %i[account_id external_id])` gera `ON CONFLICT ... DO NOTHING` sem precisar de predicado.

**Relationships**: `User has_many :accounts`, `has_many :imports, through: :accounts`, `has_many :transactions, through: :accounts`; `Account has_many :imports, dependent: :destroy`; `Import has_many :transactions, dependent: :delete_all`; `Transaction belongs_to :account, :import, :category (optional)`; `enum :category_source, { rule: "rule", manual: "manual" }`.

---

## Error Handling Strategy

| Error Scenario | Handling | User Impact |
| -------------- | -------- | ----------- |
| Extensão ou tamanho inválido, sem arquivo | validação do `Import`, nada enfileirado | 422 com erro no campo |
| `account_id` de outro usuário | `find` no escopo levanta `RecordNotFound` | 404 |
| Arquivo de outro layout / PDF sem texto / CSV com outro cabeçalho | `UnrecognizedFile` → `fail!` | "Arquivo não reconhecido como <rótulo>" |
| Linha candidata fora do formato | `UnreadableLine` → `fail!` | "Linha N não pôde ser lida: ..." |
| Fatura repetida (sequencial) | checagem dentro da transação → `fail!` | "Fatura com vencimento em dd/mm/aaaa já importada" |
| Fatura repetida (concorrente) | `RecordNotUnique` do índice parcial → rollback → `fail!` | mesma mensagem |
| `Identificador` repetido | `ON CONFLICT DO NOTHING` | conta em "já existentes" |
| `pdftotext` ausente, bug de parser, erro de banco | `StandardError` → log com id e classe → `fail!` | "Erro inesperado ao processar o arquivo" |
| Import apagado antes do job rodar | `discard_on DeserializationError` | nada |

---

## Risks & Concerns

| Concern | Location (file:line) | Impact | Mitigation |
| ------- | -------------------- | ------ | ---------- |
| Layout do PDF muda sem aviso | `app/services/importers/nubank_card.rb`, `xp_card.rb` (a criar) | `UnreadableLine`/`UnrecognizedFile` em todo import novo | tudo ou nada evita dado parcial; conferência de total pega linha perdida sem erro; fixtures de texto tornam o ajuste um teste de unidade |
| Formato de parcela no Nubank não visto na amostra | `app/services/importers/format.rb` (a criar) | parcela Nubank cai no mês da compra | mesma regex `Parcela n/m`; ajustar quando surgir uma fatura Nubank com parcela (spec IMP-19 continua valendo) |
| Fixtures PDF precisam ser anonimizadas | `spec/fixtures/files/` (a criar) | dado real no repositório | texto anonimizado à mão a partir do `pdftotext`; PDF gerado com `soffice --headless --convert-to pdf` e commitado; teste do importador com o PDF confere que o parse bate com o fixture de texto; `tmp/` já está no `.gitignore` |
| Import preso em `processing` se o worker morrer no meio | `app/services/imports/process.rb` (a criar) | status nunca termina | aceito: um usuário reenvia; fora do escopo do spec |
| Modelo chamado `Transaction` ao lado de `ActiveRecord::Base.transaction` | `app/models/transaction.rb` (a criar) | confusão de leitura; o método de classe `transaction` continua sendo o do AR | chamar sempre `ActiveRecord::Base.transaction` no service |
| Dependência de sistema no deploy | `Dockerfile` (gerado pelo Rails) | import de PDF falha em produção | adicionar `poppler-utils` aos pacotes base do Dockerfile na primeira tarefa desta slice |

---

## Tech Decisions (only non-obvious ones)

| Decision | Choice | Rationale |
| -------- | ------ | --------- |
| Importador recebe caminho, não IO | `call(path)` | `pdftotext` precisa de arquivo; `ActiveStorage::Blob#open` entrega um tempfile |
| Sinal da fatura | inverter o valor impresso nos dois cartões | as duas faturas imprimem compra positiva e crédito negativo; uma regra só |
| Deduplicação de CSV | `insert_all` + `ON CONFLICT DO NOTHING` em vez de pré-consulta | cobre corrida entre dois imports e duplicata dentro do mesmo arquivo com um único caminho |
| Broadcast | chamada explícita no service, não `broadcasts_*` no model | princípios do projeto: efeito colateral fora de callback |
| Conferência de total por layout | cada importador define o que é "compra" | Nubank imprime o total sem IOF; XP imprime despesas com IOF |
| `Data.define` para `Row`/`Result` | objetos de valor imutáveis do Ruby | sem gem, comparação por valor nos testes |
