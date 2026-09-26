# Imports Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/imports/spec.md`
**Design**: `.specs/features/imports/design.md`
**Status**: Draft

### Ajustes ao design nesta fase

- **Nomes das transições.** Viram `start`, `complete(imported:, skipped:, mismatch_cents:)` e `mark_failed(message)`, no lugar de `start!`/`complete!`/`fail!`. O `rails-dev` só aceita `!` quando existe par sem `!`, e `fail` colide com `Kernel#fail`. Transição inválida continua levantando `Import::InvalidTransition`.
- **Views.** Usam os componentes do layout (AD-010). Link "Importações" no `nav`.
- **Pendências de slices anteriores fecham aqui:**
  - ACCT-10: apagar a conta apaga imports e transações.
  - CAT-09: apagar a categoria anula `category_id` **e** `category_source` das transações. Fica num service explícito, `CategoryRemoval`, porque `dependent: :nullify` só anula o primeiro.
- **Fixtures anonimizadas.** O T5 cria as fixtures a partir das amostras reais em `tmp/samples/`, que nunca entram no git.
  - **Daniel revisa o conteúdo antes do commit**: as fixtures não podem ter nome, CPF, número de cartão, estabelecimento real identificável nem valor real.
  - Os PDFs de fixture são gerados com `soffice` a partir do texto anonimizado.
- **Dependência de sistema.** O `Dockerfile` de produção ganha `poppler-utils` no T7. O `Dockerfile.dev` já tem.

---

## Test Coverage Matrix

> Gerado a partir do código, das guidelines e da spec; confirmar antes do Execute. Guidelines encontradas:
> - `~/.claude/rules/cli.md`, `~/.claude/rules/principles.md` (services, DI pelo construtor, sem side effect em callback)
> - skill `rails-dev`, com as exceções da memória: RSpec + FactoryBot, bigint + FK, services
> - `.specs/STATE.md`: AD-001..AD-010
>
> Lições confirmadas aplicadas:
> - L-007: cada ramo de falha tem AC com resultado exato; os ACs de falha da spec já trazem o texto.
> - L-008: dono com outros usuários antes e depois.
> - L-009: textos exatos de erro e aviso, que a spec já fixa.
>
> Piso: `spec/services/*_spec.rb`, `spec/requests/*_spec.rb` e `spec/models/*_spec.rb` das slices anteriores.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Model (validações, transições, associações dependentes) | unit | Toda validação, transição permitida e proibida, e `dependent`; 1:1 com os ACs de modelo | `spec/models/**/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/models` |
| Parser / value object / matcher (puros) | unit | Todo formato de linha, sinal, data, total e erro de domínio da spec; fixtures anonimizadas | `spec/services/importers/**/*_spec.rb`, `spec/services/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/services` |
| Service de processamento / job | unit (com banco) | Todos os ramos (`completed`, cada `failed`, dedup, corrida, rollback, broadcast); 1:1 com os ACs | `spec/services/imports/**/*_spec.rb`, `spec/jobs/**/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/services spec/jobs` |
| Controller / rota / view | integration (request spec) | Toda rota: caminho feliz, edge cases e erros (422, 404 de outro usuário, redirect sem sessão, apagar em processamento); textos da spec; componentes por marcador ou classe | `spec/requests/**/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/requests` |
| Migration / fixture / Dockerfile | none | - (build gate only) | - | build gate only |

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

### Phase 1: Dados

```
T1 → T2 → T3
```

### Phase 2: Leitura dos arquivos (parsers puros)

```
T4 → T5 → T6 → T7 → T8 → T9 → T10
```

### Phase 3: Processamento

```
T11 → T12 → T13
```

### Phase 4: Interface

```
T14 → T15 → T16
```

---

## Task Breakdown

### T1: Tabela `imports` e model `Import`

**What**:
- Instala o Active Storage (`bin/rails active_storage:install`).
- Migration `imports`:
  - colunas do design, mais `total_mismatch_cents`;
  - índice único parcial `index_imports_one_completed_statement` em `(account_id, statement_due_on) WHERE status = 'completed'`.
- Model `Import`:
  - `belongs_to :account`, `has_one_attached :file`;
  - `enum :status` (pending, processing, completed, failed; default pending);
  - validação do arquivo: obrigatório, `.csv`/`.pdf`, até 5 MB, com as mensagens exatas da spec;
  - `deletable?`;
  - transições `start`, `complete(imported:, skipped:, mismatch_cents:)` e `mark_failed(message)`; transição fora de `pending → processing → completed|failed` levanta `Import::InvalidTransition`.
- `Account has_many :imports, dependent: :destroy`.
- `User has_many :imports, through: :accounts`.
- Factory `:import` com arquivo anexado.

**Where**: `app/models/import.rb`
**Depends on**: None
**Reuses**: padrão de enum de `Account`/`Category`
**Requirement**: IMP-03, IMP-04, IMP-05, IMP-14

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Model spec: arquivo `.txt` → erro "Envie um arquivo .csv ou .pdf" em `file` (IMP-03)
- [x] Model spec: arquivo de 5 MB + 1 byte → erro "Arquivo maior que 5 MB"; exatamente 5 MB é válido (IMP-04)
- [x] Model spec: sem arquivo → erro em `file` (IMP-05)
- [x] Model spec: `pending → processing → completed` e `processing → failed` funcionam e gravam contagens, diferença e mensagem
- [x] Model spec: `start` num `completed`, `complete` num `pending` e `mark_failed` num `failed` levantam `Import::InvalidTransition` e não mudam o status (IMP-14)
- [x] Model spec: `deletable?` é verdadeiro só para `completed` e `failed`
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/models spec/services spec/jobs spec/helpers`
- [x] Test count: 7+ exemplos novos, nenhum removido

**Tests**: unit
**Gate**: quick

**Commit**: `feat(imports): import model with file validation and status transitions`

---

### T2: Tabela `transactions` e model `Transaction`

**What**:
- Migration `transactions`, com as colunas e os índices do design:
  - `reference_month` indexado;
  - índice único simples em `(account_id, external_id)`.
- Model `Transaction`:
  - `belongs_to :account`, `:import` e `:category` (optional);
  - `enum :category_source` (rule, manual).
- Associações:
  - `Import has_many :transactions, dependent: :delete_all`;
  - `Account has_many :transactions`;
  - `Category has_many :transactions`;
  - `User has_many :transactions, through: :accounts`.
- Factory `:transaction`.

**Where**: `app/models/transaction.rb`
**Depends on**: T1
**Reuses**: `Import` (T1)
**Requirement**: ACCT-10, IMP-13 (parte de modelo)

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Model spec: apagar um `Import` apaga as transações dele e mantém as de outro `Import`
- [x] Model spec: apagar uma `Account` apaga os imports e as transações dela e mantém os da outra conta (ACCT-10)
- [x] Model spec: duas transações com o mesmo `external_id` na mesma conta levantam `RecordNotUnique`; em contas diferentes, ou com `external_id` nulo, as duas gravam
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/models spec/services spec/jobs spec/helpers`
- [x] Test count: 3+ exemplos novos, nenhum removido

**Tests**: unit
**Gate**: quick

**Commit**: `feat(imports): transaction model with cascades and external id uniqueness`

---

### T3: Apagar categoria volta as transações para "Sem categoria"

**What**:
- Service `CategoryRemoval.new(category).remove`, numa transação: anula `category_id` e `category_source` das transações da categoria e depois chama `category.destroy!`, que já apaga as regras.
- `CategoriesController#destroy` passa a chamá-lo.

**Where**: `app/services/category_removal.rb`
**Depends on**: T2
**Reuses**: `CategoriesController#destroy` (`app/controllers/categories_controller.rb`)
**Requirement**: CAT-09

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Request spec: `DELETE /categories/:id` de categoria com transações `rule` e `manual` deixa `category_id` e `category_source` nulos nelas, e as transações continuam existindo (CAT-09)
- [x] Request spec: transações de outra categoria não mudam
- [x] Os specs de `DELETE /categories/:id` existentes passam sem mudança
- [x] Gate check passes: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"` (fim da Phase 1)
- [x] Test count: 2+ exemplos novos, nenhum removido

**Tests**: integration
**Gate**: build

**Commit**: `feat(categories): uncategorize transactions when deleting a category`

---

### T4: Registro de importadores, erros e objetos de valor

**What**:
- `Importers.for(kind)`, com `BY_KIND`.
- Erros `Importers::UnrecognizedFile` e `Importers::UnreadableLine(line_number:, text:)`.
- `Importers::Row` e `Importers::Result`, com `#mismatch_cents`.
- `Importers::Format`, com `cents_from_br`, `cents_from_decimal`, `month_from_pt` e `reference_month`. Os valores usam `BigDecimal`, nunca `Float`.

**Where**: `app/services/importers.rb`
**Depends on**: None (Phase 1 completa)
**Reuses**: -
**Requirement**: IMP-15, IMP-18, IMP-19 (regras de formato)

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Unit: `cents_from_decimal("-65.00") == -6500` e `cents_from_decimal("1200.50") == 120050` (IMP-15)
- [x] Unit: `cents_from_br("1.234,56") == 123456` e `cents_from_br("-3.915,60") == -391560`
- [x] Unit: `month_from_pt` cobre os 12 meses (JAN..DEZ)
- [x] Unit: `reference_month` sem parcela → dia 1 de `occurred_on` (IMP-18)
- [x] Unit: com "Parcela 3/10", em qualquer caixa, e vencimento → dia 1 do vencimento (IMP-19)
- [x] Unit: `Result#mismatch_cents` → nil quando os totais são iguais ou algum é nil; `printed - parsed` quando divergem
- [x] Unit: `Importers.for` devolve o importador de cada um dos 3 `kind`
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/models spec/services spec/jobs spec/helpers`
- [x] Test count: 7+ exemplos novos, nenhum removido

**Tests**: unit
**Gate**: quick

**Commit**: `feat(imports): importer registry, value objects and format helpers`

---

### T5: Fixtures anonimizadas das 3 fontes

**What**:
- Em `spec/fixtures/files/`:
  - `nubank_checking.csv`, `nubank_card.txt` e `xp_card.txt`, reproduzindo o layout das amostras com dados inventados;
  - `nubank_card.pdf` e `xp_card.pdf`, gerados dos `.txt` com `soffice --headless --convert-to pdf`.
- O conteúdo cobre os casos da spec:
  - CSV: saída, entrada, "Pagamento de fatura", `Identificador` repetido dentro do arquivo;
  - Nubank: compra, IOF, pagamento com `−R$`, compra de dezembro numa fatura de janeiro, total impresso igual à soma das compras sem IOF;
  - XP: compra, "Parcela n/m" de compra de ano anterior, crédito negativo, linhas `Subtotal`, total "Despesas até a emissão desta fatura".
- **Antes do commit**, Daniel revisa os arquivos.

**Where**: `spec/fixtures/files/`
**Depends on**: T4
**Reuses**: formato lido nas amostras (`tmp/samples/`, só leitura)
**Requirement**: IMP-15..IMP-23, IMP-35..IMP-37 (dados de teste)

**Tools**:

- MCP: NONE
- Skill: NONE

**Done when**:

- [x] `pdftotext -layout` de cada PDF de fixture reproduz a estrutura do `.txt` correspondente: cabeçalhos, formato das linhas, totais e vencimento
- [x] `git diff --cached` não tem nenhum arquivo de `tmp/`
- [x] Daniel aprovou o conteúdo das fixtures no chat
- [x] Gate check passes: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"`

**Tests**: none
**Gate**: build

**Commit**: `test(imports): anonymized fixtures for the three sources`

---

### T6: Importador `Importers::NubankChecking`

**What**: `call(path)` lê o CSV com `CSV.read(path, encoding: "bom|utf-8", headers: true)` e devolve um `Result`.
- Cabeçalho diferente de `Data,Valor,Identificador,Descrição`, ou arquivo que não é CSV → `UnrecognizedFile`.
- Campo inválido → `UnreadableLine(line_number: n + 1, text:)`.
- Não deduplica: devolve todas as linhas, e a deduplicação acontece no insert (T11).

**Where**: `app/services/importers/nubank_checking.rb`
**Depends on**: T5
**Reuses**: `Importers::Format`, `Importers::Row`, `Importers::Result` (T4); `spec/fixtures/files/nubank_checking.csv` (T5)
**Requirement**: IMP-15, IMP-18, IMP-20, IMP-23, IMP-42, IMP-43

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Unit: o fixture devolve as linhas esperadas, cada uma com `occurred_on`, `description` idêntica à do arquivo, `amount_cents` com sinal, `reference_month` e `external_id` (IMP-15, IMP-18, IMP-20, IMP-23)
- [x] Unit: `statement_due_on` nil e totais nil
- [x] Unit: CSV só com cabeçalho → `Result` sem linhas (IMP-42)
- [x] Unit: cabeçalho diferente e arquivo binário → `UnrecognizedFile` (IMP-43)
- [x] Unit: linha com `Valor` "abc" na 3ª linha de dados → `UnreadableLine` com `line_number` 4 e o texto da linha
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/models spec/services spec/jobs spec/helpers`
- [x] Test count: 5+ exemplos novos, nenhum removido

**Tests**: unit
**Gate**: quick

**Commit**: `feat(imports): nubank checking csv importer`

---

### T7: `PdfText` e `poppler-utils` no Dockerfile de produção

**What**:
- `PdfText.call(path)` roda `Open3.capture3("pdftotext", "-layout", path, "-")` e devolve o texto.
- Status diferente de zero levanta `Importers::UnrecognizedFile`.
- `Errno::ENOENT` propaga.
- O `Dockerfile` de produção ganha `poppler-utils` nos pacotes base.

**Where**: `app/services/pdf_text.rb`
**Depends on**: T6
**Reuses**: `spec/fixtures/files/nubank_card.pdf` (T5)
**Requirement**: AD-008, IMP-10 (PDF inválido)

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Unit: o PDF de fixture devolve texto que contém "Data de vencimento"
- [x] Unit: arquivo que não é PDF → `Importers::UnrecognizedFile`
- [x] `grep poppler-utils Dockerfile` encontra o pacote na lista de pacotes base
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/models spec/services spec/jobs spec/helpers`
- [x] Test count: 2+ exemplos novos, nenhum removido

**Tests**: unit
**Gate**: quick

**Commit**: `feat(imports): pdf text extraction with pdftotext`

---

### T8: Importador `Importers::NubankCard`

**What**: `initialize(pdf_text: PdfText)` e `call(path)` aplicam as regras do design.
- O arquivo só é reconhecido com o vencimento `Data de vencimento: DD MMM AAAA` e o cabeçalho `TRANSAÇÕES`.
- Linhas candidatas vêm depois de `TRANSAÇÕES`.
- Sinal: `−R$` (U+2212) → positivo; sem sinal → negativo.
- Ano: o do vencimento, ou o anterior quando a data montada fica depois do vencimento.
- Total impresso vs. soma das compras sem IOF.

**Where**: `app/services/importers/nubank_card.rb`
**Depends on**: T7
**Reuses**: `PdfText` (T7); `Importers::Format` (T4); `spec/fixtures/files/nubank_card.txt` e `.pdf` (T5)
**Requirement**: IMP-16, IMP-17, IMP-18, IMP-20, IMP-21, IMP-22, IMP-23, IMP-35, IMP-44

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Unit, com `pdf_text` injetado devolvendo o `.txt`:
  - compra e IOF negativos (IMP-16);
  - pagamento com `−R$` positivo (IMP-17);
  - `statement_due_on` igual ao vencimento impresso (IMP-22);
  - descrição idêntica à do arquivo (IMP-23).
- [x] Unit: compra "15 DEZ" numa fatura com vencimento em janeiro → `occurred_on` em dezembro do ano anterior (IMP-21)
- [x] Unit: `printed_total_cents` e `parsed_total_cents` do fixture são iguais, e o total ignora IOF (IMP-35)
- [x] Unit: texto sem "Data de vencimento", ou sem `TRANSAÇÕES` → `UnrecognizedFile` (IMP-44)
- [x] Unit: linha candidata fora do formato → `UnreadableLine`
- [x] Unit: `call` com o PDF de fixture e o `PdfText` real devolve o mesmo `Result` que o `.txt`
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/models spec/services spec/jobs spec/helpers`
- [x] Test count: 6+ exemplos novos, nenhum removido

**Tests**: unit
**Gate**: quick

**Commit**: `feat(imports): nubank card pdf importer`

---

### T9: Importador `Importers::XpCard`

**What**: `initialize(pdf_text: PdfText)` e `call(path)` aplicam as regras do design.
- O arquivo só é reconhecido com "Cartão XP" e com "Vencimento" seguido de `dd/mm/aaaa` na linha de baixo.
- Linhas candidatas começam com `dd/mm/aa`.
- O valor impresso na fatura é invertido.
- A parcela mantém a data original.
- Total: "Despesas até a emissão desta fatura" vs. a soma dos valores positivos da fatura.

**Where**: `app/services/importers/xp_card.rb`
**Depends on**: T8
**Reuses**: `PdfText` (T7); `Importers::Format` (T4); `spec/fixtures/files/xp_card.txt` e `.pdf` (T5)
**Requirement**: IMP-16, IMP-17, IMP-19, IMP-20, IMP-22, IMP-23, IMP-35, IMP-44

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Unit:
  - compra `47,30` → `-4730` (IMP-16);
  - crédito `-3.915,60` → `391560` (IMP-17);
  - descrição idêntica à do arquivo (IMP-23).
- [x] Unit: linha "Parcela 2/5" de compra de 2025 → `occurred_on` com a data de 2025 e `reference_month` no mês do vencimento (IMP-19, IMP-20)
- [x] Unit: `statement_due_on` igual à data impressa abaixo de "Vencimento" (IMP-22)
- [x] Unit: linhas `Subtotal` e cabeçalhos de portador não viram transação
- [x] Unit: totais impresso e interpretado do fixture são iguais (IMP-35)
- [x] Unit: texto sem "Cartão XP" ou sem vencimento → `UnrecognizedFile` (IMP-44)
- [x] Unit: linha candidata fora do formato → `UnreadableLine`
- [x] Unit: `call` com o PDF de fixture e o `PdfText` real devolve o mesmo `Result` que o `.txt`
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/models spec/services spec/jobs spec/helpers`
- [x] Test count: 7+ exemplos novos, nenhum removido

**Tests**: unit
**Gate**: quick

**Commit**: `feat(imports): xp card pdf importer`

---

### T10: `CategoryMatcher`

**What**:
- `CategoryMatcher.for(user)` carrega as regras do usuário ordenadas por `id`.
- `category_id_for(description)` compara ignorando maiúsculas:
  - vence o `pattern` mais longo;
  - em empate de tamanho, vence o menor `id`;
  - sem regra que case, devolve nil.

**Where**: `app/services/category_matcher.rb`
**Depends on**: T9
**Reuses**: `CategoryRule` (slice categories)
**Requirement**: IMP-31, IMP-32, IMP-33

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Unit: "PAGAMENTO DE FATURA" casa com a regra "Pagamento de fatura" (IMP-31)
- [x] Unit: "Pagamento em 05/09" casa com "Pagamento em " (com espaço) e não casa "Pagamento em" sem o espaço seguinte; a regra que tem o espaço final exige o espaço na descrição
- [x] Unit: "Uber" (id menor) e "Uber Eats" casando com "UBER EATS PEDIDO" → vence "Uber Eats" (IMP-32)
- [x] Unit: dois padrões de mesmo tamanho casando → vence o de menor `id` (IMP-32)
- [x] Unit: nenhuma regra casa → nil (IMP-33)
- [x] Unit: regras de outro usuário não são consideradas
- [x] Gate check passes: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"` (fim da Phase 2)
- [x] Test count: 6+ exemplos novos, nenhum removido

**Tests**: unit
**Gate**: build

**Commit**: `feat(imports): category matcher by longest pattern`

---

### T11: `Imports::Process`, caminho principal e falhas do arquivo

**What**: `Imports::Process.new(import, importer:, matcher:)` com `#call`.
- `start`; lê o arquivo com `import.file.open` e roda o `importer`.
- `persist` dentro de `ActiveRecord::Base.transaction`:
  - monta as linhas com categoria e `category_source` `rule` pelo matcher;
  - `Transaction.insert_all(..., unique_by: %i[account_id external_id], returning: %w[id])`;
  - `complete` com `imported`, `skipped` e `mismatch_cents`.
- Tratamento de erros:
  - `UnrecognizedFile` → `mark_failed("Arquivo não reconhecido como <rótulo>")`;
  - `UnreadableLine` → `mark_failed("Linha <n> não pôde ser lida: <texto até 80>")`;
  - `StandardError` → log `[Import <id>] <Classe>: <mensagem>` e `mark_failed("Erro inesperado ao processar o arquivo")`.
- Sem broadcast ainda (T13).

**Where**: `app/services/imports/process.rb`
**Depends on**: None (Phase 2 completa)
**Reuses**: importadores (T6, T8, T9), `CategoryMatcher` (T10), transições de `Import` (T1), fixtures (T5)
**Requirement**: IMP-07, IMP-09, IMP-10, IMP-11, IMP-12, IMP-13, IMP-24, IMP-26, IMP-29, IMP-31, IMP-33, IMP-34, IMP-36, IMP-37, IMP-42, IMP-45

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Service spec: o CSV de fixture → `completed`, `imported_count` igual ao número de linhas distintas e transações com os campos do `Result`; o status passou por `processing` (IMP-07, IMP-09)
- [x] Service spec: `Identificador` repetido no arquivo e `Identificador` já gravado na conta viram `skipped_count`; o mesmo `Identificador` em outra conta é importado (IMP-24, IMP-26, IMP-45)
- [x] Service spec: CSV só com cabeçalho → `completed` com 0 e 0 (IMP-42)
- [x] Service spec: fatura com duas linhas idênticas grava as duas (IMP-29)
- [x] Service spec: linha "Pagamento de fatura" com as regras padrão → Transferência com `rule`; linha sem regra → categoria e origem nulas (IMP-31, IMP-33)
- [x] Service spec: fatura XP numa conta `nubank_card` → `failed` com "Arquivo não reconhecido como Cartão Nubank" e zero transações (IMP-10)
- [x] Service spec: importer que levanta `UnreadableLine` → `failed` com "Linha 4 não pôde ser lida: <texto truncado em 80>" e zero transações (IMP-11)
- [x] Service spec: importer que levanta `RuntimeError` → `failed` com "Erro inesperado ao processar o arquivo", zero transações e log com o id e a classe (IMP-12)
- [x] Service spec: erro no `complete`, depois do `insert_all` → nenhuma transação fica gravada (IMP-13, IMP-34)
- [x] Service spec: `Result` com totais divergentes → `completed` com `total_mismatch_cents` igual à diferença; totais iguais → nil (IMP-36, IMP-37)
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/models spec/services spec/jobs spec/helpers`
- [x] Test count: 10+ exemplos novos, nenhum removido

**Tests**: unit
**Gate**: quick

**Commit**: `feat(imports): process imports all or nothing with rule categories`

---

### T12: Fatura já importada, inclusive em corrida

**What**: Em `persist`, antes de gravar:
- Se já existe um `Import` `completed` na conta com o mesmo `statement_due_on`, aplica `mark_failed("Fatura com vencimento em dd/mm/aaaa já importada")`.
- Se o `complete` levanta `ActiveRecord::RecordNotUnique` (o índice parcial numa corrida), faz rollback e aplica o mesmo `mark_failed`.

**Where**: `app/services/imports/process.rb` (modify)
**Depends on**: T11
**Reuses**: índice parcial do T1
**Requirement**: IMP-27, IMP-28, IMP-30

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Service spec: segunda importação da mesma fatura → `failed` com "Fatura com vencimento em 09/09/2026 já importada" (data do fixture) e zero transações novas (IMP-27)
- [x] Service spec: com o `Import` anterior `failed`, ou apagado, a nova importação fica `completed` (IMP-28)
- [x] Service spec: um `completed` concorrente criado depois da checagem e antes do `complete`, simulado injetando o insert, termina o segundo como `failed` com a mesma mensagem e sem transações (IMP-30)
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/models spec/services spec/jobs spec/helpers`
- [x] Test count: 3+ exemplos novos, nenhum removido

**Tests**: unit
**Gate**: quick

**Commit**: `feat(imports): reject a statement already imported, also under concurrency`

---

### T13: `ImportJob` e broadcast do status

**What**:
- `ImportJob#perform(import)` chama `Imports::Process.new(import).call`, com `discard_on ActiveJob::DeserializationError`.
- O `Imports::Process` faz broadcast explícito depois de cada mudança de status, com `Turbo::StreamsChannel.broadcast_replace_to(import, target: dom_id(import), partial: "imports/import", locals: { import: })`.
- A partial `imports/_import` mínima mostra status, contagens, mensagem e diferença. O T15 a completa.

**Where**: `app/jobs/import_job.rb`
**Depends on**: T12
**Reuses**: `Imports::Process` (T11, T12)
**Requirement**: IMP-07, IMP-08

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [ ] Job spec: `perform_now` com o CSV de fixture deixa o `Import` `completed`
- [ ] Job spec: import apagado antes de rodar → o job é descartado sem erro
- [ ] Service spec: um processamento com sucesso gera 2 broadcasts no stream do import (`processing` e `completed`), cada um com o status renderizado (IMP-08)
- [ ] Gate check passes: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"` (fim da Phase 3)
- [ ] Test count: 3+ exemplos novos, nenhum removido

**Tests**: unit
**Gate**: build

**Commit**: `feat(imports): import job with live status broadcast`

---

### T14: Enviar arquivo

**What**:
- `resources :imports, only: %i[ new create show ]`.
- `ImportsController#new`:
  - sem contas, mostra `empty_state_tag` "Cadastre uma conta antes de importar" com link para `/accounts/new`;
  - com contas, mostra o formulário com `field_tag` (select de conta e `file_field`).
- `#create`:
  - `Current.user.accounts.find(params[:import][:account_id])`;
  - inválido → 422;
  - válido → `ImportJob.perform_later` e 302 para `/imports/:id`.
- `#show` mínimo, com a partial do T13.
- Link "Importações" no `nav`.

**Where**: `app/controllers/imports_controller.rb`
**Depends on**: None (Phase 3 completa)
**Reuses**: `ComponentsHelper`, `nav_link_tag`, `sign_in_as`, padrão de `AccountsController`
**Requirement**: IMP-01, IMP-02, IMP-03, IMP-04, IMP-05, IMP-06

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [ ] Request spec: sem contas, `/imports/new` tem "Cadastre uma conta antes de importar", link para `/accounts/new` e nenhum `form` de upload (IMP-01)
- [ ] Request spec: CSV válido na conta do usuário da sessão (com outros usuários antes e depois) → `Import` `pending` com arquivo, `ImportJob` enfileirado e 302 para `/imports/:id` (IMP-02)
- [ ] Request spec: `.txt` → 422 com "Envie um arquivo .csv ou .pdf"; mais de 5 MB → 422 com "Arquivo maior que 5 MB"; sem arquivo → 422 com `#file_error`; nada gravado e nada enfileirado (IMP-03, IMP-04, IMP-05)
- [ ] Request spec: `account_id` de outro usuário → 404 e nada gravado (IMP-06)
- [ ] Request spec: sem sessão, `/imports/new` → 302 para `/session/new`
- [ ] Request spec: o `nav` tem "Importações" com `aria-current` em `/imports/new`
- [ ] Gate check passes: `docker compose run --rm web bundle exec rspec`
- [ ] Test count: 8+ exemplos novos, nenhum removido

**Tests**: integration
**Gate**: full

**Commit**: `feat(imports): upload a file to an account`

---

### T15: Página do import com atualização ao vivo

**What**: `show` completo:
- `turbo_stream_from @import`;
- partial `imports/_import`, com:
  - status em português ("Pendente", "Processando", "Concluído", "Falhou");
  - "<n> importadas, <m> já existentes";
  - a `error_message`;
  - "Diferença de R$ X entre o total da fatura e as linhas importadas" quando houver.
- 404 para import de outro usuário.

**Where**: `app/views/imports/show.html.erb`
**Depends on**: T14
**Reuses**: partial do T13
**Requirement**: IMP-08, IMP-25, IMP-36, IMP-37, IMP-41

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [ ] Request spec: `/imports/:id` tem `turbo-cable-stream-source` com o stream do import, e o elemento `#import_<id>` (IMP-08)
- [ ] Request spec: import `completed` de CSV mostra "3 importadas, 1 já existentes" com os números do import (IMP-25)
- [ ] Request spec: import `failed` mostra a `error_message`
- [ ] Request spec: com `total_mismatch_cents` 1234 → "Diferença de R$ 12,34 entre o total da fatura e as linhas importadas"; com nil → sem o aviso (IMP-36, IMP-37)
- [ ] Request spec: `show` de import de outro usuário → 404 (IMP-41)
- [ ] Gate check passes: `docker compose run --rm web bundle exec rspec`
- [ ] Test count: 5+ exemplos novos, nenhum removido

**Tests**: integration
**Gate**: full

**Commit**: `feat(imports): live import status page`

---

### T16: Listar e apagar imports

**What**:
- `index`:
  - `table_tag` com conta, data de envio (`dd/mm/aaaa hh:mm`), status e contagens, do mais recente ao mais antigo;
  - estado vazio com o botão "Importar arquivo".
- `destroy`:
  - só quando `deletable?`: apaga o import, o arquivo e as transações, e redireciona 303 para `/imports`;
  - senão, redireciona para `/imports/:id` com "Aguarde o processamento terminar".
- Nesta tarefa a spec muda o AC 2 de "Listar e desfazer" de 302 para 303, e registra a mudança nas Assumptions.

**Where**: `app/controllers/imports_controller.rb` (modify)
**Depends on**: T15
**Reuses**: `table_tag`, `empty_state_tag`, `action_button_tag`
**Requirement**: IMP-38, IMP-39, IMP-40, IMP-41

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [ ] Request spec: `/imports` lista só os imports das contas do usuário, do mais recente ao mais antigo, com conta, data, status e contagens (IMP-38)
- [ ] Request spec: apagar um import `completed` apaga o import, o blob do arquivo e as transações, e redireciona 303 para `/imports` (IMP-39)
- [ ] Request spec: apagar um import `pending` ou `processing` → redirect para `/imports/:id` com "Aguarde o processamento terminar", sem apagar nada (IMP-40)
- [ ] Request spec: `destroy` de import de outro usuário → 404 (IMP-41)
- [ ] Request spec: sem imports, aparece o estado vazio
- [ ] Gate check passes: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"` (fim da Phase 4)
- [ ] Test count: 5+ exemplos novos, nenhum removido

**Tests**: integration
**Gate**: build

**Commit**: `feat(imports): list and delete imports`

---

## Phase Execution Map

```
Phase 1 → Phase 2 → Phase 3 → Phase 4

Phase 1:  T1 → T2 → T3
Phase 2:  T4 → T5 → T6 → T7 → T8 → T9 → T10
Phase 3:  T11 → T12 → T13
Phase 4:  T14 → T15 → T16
```

São 16 tarefas, empacotadas em lotes de cerca de 7 tarefas sem quebrar fases:

| Lote | Fases | Tarefas | Perfil |
| ---- | ----- | ------- | ------ |
| 1 | Phase 1 | T1–T3 (3) | schema e models, mecânico |
| 2 | Phase 2 | T4–T10 (7) | parsers, domínio central; o T5 para para revisão de Daniel |
| 3 | Phases 3 e 4 | T11–T16 (6) | processamento e interface |

Os lotes rodam em sequência e só começam depois de o anterior reportar todas as tarefas completas. Depois do T16, roda o Verifier.

---

## Task Granularity Check

| Task | Scope | Status |
| ---- | ----- | ------ |
| T1: `Import` | 1 model + a migration dele + a instalação do Active Storage | ⚠️ Active Storage é pré-requisito do anexo, coeso |
| T2: `Transaction` | 1 model + a migration dele | ✅ Granular |
| T3: `CategoryRemoval` | 1 service + troca de 1 chamada no controller | ✅ Granular |
| T4: registro e valores | 4 arquivos pequenos em `app/services/importers*` | ⚠️ Coesos: contrato comum dos importadores |
| T5: fixtures | 5 arquivos de dados | ⚠️ Dados de teste de uma vez, para Daniel revisar juntos |
| T6: `NubankChecking` | 1 parser | ✅ Granular |
| T7: `PdfText` | 1 wrapper + 1 linha no Dockerfile | ✅ Granular |
| T8: `NubankCard` | 1 parser | ✅ Granular |
| T9: `XpCard` | 1 parser | ✅ Granular |
| T10: `CategoryMatcher` | 1 service | ✅ Granular |
| T11: `Imports::Process` | 1 service, caminho principal | ⚠️ Maior tarefa; o que dá para separar (dedup de fatura, broadcast) já está no T12 e no T13 |
| T12: fatura repetida | 1 método no service | ✅ Granular |
| T13: job + broadcast | 1 job + a chamada de broadcast + a partial mínima | ✅ Granular |
| T14: upload | new/create + rota + link no `nav` | ⚠️ Mesmo padrão do T2 de accounts |
| T15: show | 1 view + partial | ✅ Granular |
| T16: index/destroy | 2 ações | ✅ Granular |

## Diagram-Definition Cross-Check

| Task | Depends On (task body) | Diagram Shows | Status |
| ---- | ---------------------- | ------------- | ------ |
| T1 | None | início da Phase 1 | ✅ Match |
| T2 | T1 | T1 → T2 | ✅ Match |
| T3 | T2 | T2 → T3 | ✅ Match |
| T4 | None (Phase 1 completa) | início da Phase 2 | ✅ Match |
| T5 | T4 | T4 → T5 | ✅ Match |
| T6 | T5 | T5 → T6 | ✅ Match |
| T7 | T6 | T6 → T7 | ✅ Match |
| T8 | T7 | T7 → T8 | ✅ Match |
| T9 | T8 | T8 → T9 | ✅ Match |
| T10 | T9 | T9 → T10 | ✅ Match |
| T11 | None (Phase 2 completa) | início da Phase 3 | ✅ Match |
| T12 | T11 | T11 → T12 | ✅ Match |
| T13 | T12 | T12 → T13 | ✅ Match |
| T14 | None (Phase 3 completa) | início da Phase 4 | ✅ Match |
| T15 | T14 | T14 → T15 | ✅ Match |
| T16 | T15 | T15 → T16 | ✅ Match |

## Test Co-location Validation

| Task | Code Layer Created/Modified | Matrix Requires | Task Says | Status |
| ---- | --------------------------- | --------------- | --------- | ------ |
| T1 | Model + migration | unit | unit | ✅ OK |
| T2 | Model + migration | unit | unit | ✅ OK |
| T3 | Service + controller | integration | integration | ✅ OK |
| T4 | Value objects / helpers puros | unit | unit | ✅ OK |
| T5 | Fixtures | none | none | ✅ OK |
| T6 | Parser | unit | unit | ✅ OK |
| T7 | Wrapper + Dockerfile | unit | unit | ✅ OK |
| T8 | Parser | unit | unit | ✅ OK |
| T9 | Parser | unit | unit | ✅ OK |
| T10 | Matcher | unit | unit | ✅ OK |
| T11 | Service de processamento | unit | unit | ✅ OK |
| T12 | Service de processamento | unit | unit | ✅ OK |
| T13 | Job + service + partial | unit | unit | ✅ OK |
| T14 | Controller + view + rota | integration | integration | ✅ OK |
| T15 | View | integration | integration | ✅ OK |
| T16 | Controller + view | integration | integration | ✅ OK |
