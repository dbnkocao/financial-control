# Import Formats Specification

Fonte: `.design/formatos-de-importacao.md` (confirmado por Daniel, 2026-09-28) › todas as slices. Substitui `.design/controle-de-gastos.md` › Key decision 7. Depende de: authentication (`User`), accounts, imports (`Import`, `Imports::Process`, `CategoryMatcher`).

Supersede parcial: `AD-004` (`.specs/STATE.md`) fica `superseded by AD-012`. `accounts/spec.md` (`ACCT-02`, `ACCT-05`, `ACCT-12`, `ACCT-13` e os rótulos de `kind`) e `imports/spec.md` (`IMP-02`, `IMP-10`, `IMP-43`) continuam como registro histórico do que existia antes desta feature — não são editados; esta spec documenta o comportamento que os substitui.

## Problem Statement

Hoje um banco novo exige uma classe Ruby, um valor novo no enum `Account#kind`, um label i18n e um deploy. Daniel quer demonstrar, na banca da pós, que um formato de importação novo entra por cadastro, sem código nem deploy. Nenhum banco novo é necessário para uso real hoje — o motivo é demonstração, não demanda. Os três formatos atuais (conta Nubank CSV, fatura Nubank PDF, fatura XP PDF) têm de continuar funcionando exatamente como hoje, agora como formatos cadastrados em vez de classes.

## Goals

- [ ] Um formato de importação novo (CSV) é cadastrado, testado na prévia e usado numa importação real sem alterar código nem fazer deploy.
- [ ] Os três fixtures atuais (`nubank_checking.csv`, `nubank_card.pdf`, `xp_card.pdf`) produzem, pelos formatos padrão, exatamente as mesmas linhas, vencimento e totais que as specs de `Importers::NubankChecking`/`NubankCard`/`XpCard` esperam hoje.
- [ ] Nenhum formato cadastrado pelo usuário pode travar o `ImportJob` (regex sem limite de tempo).

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Formato de arquivo OFX | outro `file_type`; entra depois como valor novo do vocabulário |
| Executar código ou script enviado pelo usuário | inaceitável rodar código arbitrário no servidor |
| Formatos compartilhados entre usuários ou papel de admin | não existe papel hoje; cada `ImportFormat` pertence a um usuário (AD-005) |
| Reprocessar `Transaction` já importadas quando o `ImportFormat` muda | reimportar continua sendo apagar o `Import` e reenviar (AD-003) |
| PDF escaneado (imagem) ou protegido por senha | fora desde o design original; amostras são texto extraível |
| Editor visual de regex (construtor visual, destaque de sintaxe) | público é quem escreve regex; campos de texto puro bastam |
| Mudar o vínculo `Account` → `ImportFormat` depois de criado | como `kind` hoje; trocar de formato exige apagar e recriar a `Account` |
| Migração de dados de `Account`/`User` existentes | o sistema não está em produção nem em uso hoje (decisão de Daniel, 2026-09-28); a migração de schema recria `accounts.kind` como `import_format_id` diretamente, e o banco de desenvolvimento é resetado (`db:reset`) |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | --------------- | --------- | ---------- |
| Correção ao vocabulário do design: `due_date_pattern` | sempre grupos `day` + `month` + `year` (nunca um grupo `date` único); `month` aceita 2 dígitos numéricos ou abreviação pt (`JAN`…`DEZ`) | o design original reusava `date_format` tanto pro vencimento quanto pra linha, mas na fatura XP o vencimento tem ano com 4 dígitos (`dd/mm/aaaa`) e a linha tem ano com 2 (`dd/mm/aa`) — o mesmo campo não serve pros dois; grupos separados eliminam a ambiguidade sem precisar de um `due_date_format` a mais | n |
| Limite de tempo de regex (Key decision 5) | `Regexp.timeout = 2` segundos, global (`config/initializers`) | generoso pra fatura de PDF com muitas linhas; curto o bastante pra nunca travar o `ImportJob` de forma perceptível | y |
| Specs antigas (`accounts`, `imports`) que citam `kind` | mantidas sem edição, como registro histórico | decisão de Daniel (2026-09-28): a spec nova documenta a mudança e cita os IDs antigos que ela substitui, em vez de reescrever entregas já `Verified` | y |
| Mensagem de regex inválida no cadastro | o texto da `RegexpError` levantada pelo Ruby, sem tradução, no campo do padrão | "mensagem do compilador" (design); é uso interno de quem escreve regex, não texto de usuário final | n |
| Mensagem de grupo nomeado faltando | "O padrão da linha precisa do grupo `<nome>`" (um faltando) ou "...dos grupos `<nome1>` e `<nome2>`" (mais de um), na ordem description → amount → (date ou day+month) | texto do design, generalizado pra qualquer combinação de grupos faltando | n |
| `date_format` quando a linha usa grupos `day`+`month` (sem grupo `date`) | campo ignorado (pode ficar em branco) | o ano vem sempre do vencimento e o mês é interpretado como abreviação pt ou número, sem precisar de `strptime`; só a combinação com um grupo `date` completo (CSV, ou PDF com `date` na própria linha) precisa de `date_format` | n |
| Regra de sinal final (`sign` + grupo `credit` opcional) | 1) interpreta o texto do grupo `amount` com `amount_format` (o próprio texto pode já trazer um `-`); 2) aplica `sign` (`negate` inverte, `as_is` mantém); 3) se o grupo `credit` existir no padrão e casar nessa linha, o valor final é positivo, sobrescrevendo o passo 2 | reproduz os três importadores atuais exatamente: conta Nubank (`as_is`, sem `credit`), fatura Nubank (`negate` + `credit` pelo marcador `−`), fatura XP (`negate`, sem `credit`, sinal já embutido no texto de pagamentos/estornos) | n |
| Rota da prévia | `POST /import_formats/:id/preview`, síncrona (sem Solid Queue) | design (Preview slice); 5 MB e 2s de timeout mantêm a requisição rápida | y |
| Nome dos 3 formatos padrão | "Conta Nubank", "Cartão Nubank", "Cartão XP" (mesmo texto dos rótulos de `kind` hoje) | preserva o texto que o usuário já vê em `/accounts`; evita confundir quem já usa o app | y |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Cadastrar formato de importação ⭐ MVP

**User Story**: Como usuário, quero cadastrar um formato de importação (CSV ou PDF) descrevendo seus padrões, para importar arquivos de uma fonte nova sem pedir código.

**Why P1**: é a porta do design (Key decision 1) — sem cadastro válido não há formato pra usar.

**Acceptance Criteria**:

1. WHEN o usuário envia `POST /import_formats` com `name` não vazio e único (sem diferenciar maiúsculas) entre os formatos dele, `file_type` (`csv` ou `pdf`) e os campos obrigatórios do `file_type` THEN o sistema SHALL gravar o `ImportFormat` para o usuário da sessão e redirecionar (302) para `/import_formats`.
2. IF `name` está em branco ou já existe (sem diferenciar maiúsculas) entre os formatos do mesmo usuário THEN o sistema SHALL responder 422 com erro no campo `name` e SHALL não gravar.
3. IF `file_type` é `csv` e falta `csv_header`, `date_column`, `amount_column` ou `description_column` THEN o sistema SHALL responder 422 com erro no campo faltando e SHALL não gravar.
4. IF `file_type` é `pdf` e falta `candidate_pattern` ou `line_pattern` THEN o sistema SHALL responder 422 com erro no campo faltando e SHALL não gravar.
5. IF algum campo de padrão (`due_date_pattern`, `section_pattern`, `candidate_pattern`, `line_pattern`, `printed_total_pattern`) não compila como expressão regular Ruby THEN o sistema SHALL responder 422 com a mensagem do erro de compilação no campo desse padrão e SHALL não gravar.
6. IF `line_pattern` compila mas falta o grupo nomeado `description`, `amount`, ou (`date` e também `day`/`month` ausentes) THEN o sistema SHALL responder 422 no campo `line_pattern` com "O padrão da linha precisa do grupo description" (adaptado ao(s) grupo(s) faltando, ver Assumptions) e SHALL não gravar.
7. IF `line_pattern` usa os grupos `day` e `month` (sem grupo `date`) e `due_date_pattern` está em branco THEN o sistema SHALL responder 422 no campo `due_date_pattern` com "Datas sem ano precisam do padrão de vencimento" e SHALL não gravar.
8. IF `due_date_pattern` está preenchido e, depois de compilar, falta o grupo `day`, `month` ou `year` THEN o sistema SHALL responder 422 no campo `due_date_pattern` com o mesmo formato de mensagem da AC 6 e SHALL não gravar.
9. WHEN `file_type` é `csv` e os campos exclusivos de `pdf` vêm preenchidos no formulário (ou vice-versa) THEN o sistema SHALL gravá-los como `nil`, ignorando o valor enviado.
10. The system SHALL listar em `/import_formats` só os formatos do usuário da sessão, ordenados por nome (sem diferenciar maiúsculas).
11. WHEN o usuário edita um `ImportFormat` com dados válidos THEN o sistema SHALL atualizar e redirecionar (302) para `/import_formats`; as AC 2-9 valem também pra edição.
12. IF o usuário tenta apagar um `ImportFormat` usado por ao menos uma `Account` THEN o sistema SHALL responder com redirect (303) para `/import_formats` e alerta "Formato usado por N contas" (`N` = quantidade de contas) e SHALL não apagar.
13. WHEN o usuário apaga um `ImportFormat` sem nenhuma `Account` usando THEN o sistema SHALL apagar e redirecionar (303) para `/import_formats`.
14. IF `:id` de `edit`, `update`, `destroy` ou `preview` pertence a um `ImportFormat` de outro usuário THEN o sistema SHALL responder 404.

**Independent Test**: cadastrar um `ImportFormat` CSV com colunas de um extrato fictício e ver o formato na lista, disponível na criação de conta.

---

### P1: Formatos padrão no cadastro ⭐ MVP

**User Story**: Como usuário novo, quero já ter os 3 formatos usados hoje (conta Nubank, cartão Nubank, cartão XP) sem precisar cadastrar nada.

**Why P1**: sem isso todo usuário novo teria de recriar os 3 formatos manualmente antes de importar qualquer coisa.

**Acceptance Criteria**:

1. WHEN um `User` é criado THEN o sistema SHALL criar, na mesma transação, os `ImportFormat` "Conta Nubank" (`csv`), "Cartão Nubank" (`pdf`) e "Cartão XP" (`pdf`), com os padrões da AC 2-4.
2. The system SHALL configurar "Conta Nubank" com `csv_header` igual a `Data,Valor,Identificador,Descrição`, colunas `Data`/`Valor`/`Descrição`/`Identificador`, `date_format` `%d/%m/%Y`, `amount_format` `decimal_point`, `sign` `as_is`.
3. The system SHALL configurar "Cartão Nubank" com vencimento por `day`+`month`+`year`, `section_pattern` que reconhece a seção `TRANSAÇÕES`, `line_pattern` com grupos `day`+`month`+`description`+`amount`+`credit` opcional, `amount_format` `decimal_comma`, `sign` `negate`, `printed_total_pattern` que reconhece "Total de compras de todos os cartões", `total_excluded_prefix` `IOF`.
4. The system SHALL configurar "Cartão XP" com `identification_text` "Cartão XP", vencimento por `day`+`month`+`year` na linha abaixo do rótulo "Vencimento", `line_pattern` com grupos `date`+`description`+`amount`, `date_format` `%d/%m/%y`, `amount_format` `decimal_comma`, `sign` `negate`, `printed_total_pattern` que reconhece "Despesas até a emissão desta fatura".

**Independent Test**: criar um `User` e ver os 3 formatos em `/import_formats` sem nenhuma ação manual.

---

### P1: Importar CSV por um formato cadastrado ⭐ MVP

**User Story**: Como usuário, quero importar um extrato CSV usando o formato de colunas que cadastrei.

**Why P1**: substitui `Importers::NubankChecking` sem perder nenhum comportamento validado (paridade).

**Acceptance Criteria**:

1. WHEN o `Import` usa uma `Account` cujo `ImportFormat` é `csv` e o cabeçalho do arquivo é exatamente `csv_header` THEN o sistema SHALL ler cada linha usando `date_column`, `amount_column`, `description_column` e, se presente, `identifier_column`.
2. IF o cabeçalho do arquivo não é exatamente `csv_header` THEN o sistema SHALL marcar o `Import` `failed` com "Arquivo não reconhecido como <nome do ImportFormat>" e zero transações.
3. WHEN uma linha tem `date_column`, `amount_column` ou `description_column` em branco, ou a data não bate com `date_format` THEN o sistema SHALL marcar o `Import` `failed` com "Linha <n> não pôde ser lida: <linha em CSV>" e zero transações.
4. WHEN `identifier_column` está configurado THEN o sistema SHALL gravar seu valor como `external_id` da `Transaction`; quando não está configurado, `external_id` SHALL ser `nil`.
5. The system SHALL interpretar `amount_column` com `amount_format` (`decimal_point` ou `decimal_comma`) e gravar `amount_cents` com o sinal do próprio valor (`sign` `as_is` de "Conta Nubank" não altera o sinal lido).

**Independent Test**: importar `spec/fixtures/files/nubank_checking.csv` pelo formato "Conta Nubank" e obter as mesmas transações que a spec atual de `Importers::NubankChecking` espera.

---

### P1: Importar PDF por um formato cadastrado ⭐ MVP

**User Story**: Como usuário, quero importar a fatura em PDF de um cartão usando os padrões de texto que cadastrei.

**Why P1**: substitui `Importers::NubankCard` e `Importers::XpCard` sem perder nenhum comportamento validado (paridade).

**Acceptance Criteria**:

1. IF `identification_text` está configurado e o texto extraído do PDF não o contém THEN o sistema SHALL marcar o `Import` `failed` com "Arquivo não reconhecido como <nome do ImportFormat>" e zero transações.
2. IF `due_date_pattern` está configurado e não casa em nenhum lugar do texto extraído THEN o sistema SHALL marcar o `Import` `failed` com "Arquivo não reconhecido como <nome do ImportFormat>" e zero transações.
3. WHEN `due_date_pattern` casa THEN o sistema SHALL gravar `statement_due_on` no `Import` com a data dos grupos `day`+`month`+`year` (mês numérico ou abreviação pt).
4. IF `section_pattern` está configurado e não casa em nenhuma linha THEN o sistema SHALL marcar o `Import` `failed` com "Arquivo não reconhecido como <nome do ImportFormat>" e zero transações; quando casa, o sistema SHALL ignorar toda linha antes dela.
5. WHEN uma linha casa com `candidate_pattern` mas não casa com `line_pattern`, ou a data extraída é inválida THEN o sistema SHALL marcar o `Import` `failed` com "Linha <n> não pôde ser lida: <texto da linha>" e zero transações.
6. WHEN `line_pattern` usa os grupos `day`+`month` (sem `date`) e a data resultante com o ano do vencimento fica depois de `statement_due_on` THEN o sistema SHALL usar o ano anterior (mesma regra de `Importers::NubankCard` hoje).
7. WHEN `line_pattern` usa um grupo `date` completo THEN o sistema SHALL interpretá-lo com `date_format`.
8. The system SHALL interpretar o texto do grupo `amount` com `amount_format`, aplicar `sign` (`negate` inverte o sinal lido, `as_is` mantém), e, WHEN o grupo `credit` existe no `line_pattern` e casa na linha, SHALL gravar o valor final como positivo independentemente de `sign`.
9. WHERE `printed_total_pattern` está configurado, WHEN o `Import` termina THEN o sistema SHALL comparar o valor do grupo `amount` desse padrão à soma das compras (linhas negativas), excluindo as com descrição começando por `total_excluded_prefix` quando configurado, e gravar a diferença em `total_mismatch_cents` (mesmo comportamento de `IMP-35`-`IMP-37`).
10. WHEN a descrição de uma linha contém `Parcela <n>/<m>` THEN o sistema SHALL gravar `reference_month` pelo mês de `statement_due_on` (regra inalterada de `Importers::Format`).

**Independent Test**: importar `spec/fixtures/files/nubank_card.pdf` pelo formato "Cartão Nubank" e `spec/fixtures/files/xp_card.pdf` pelo formato "Cartão XP", obtendo as mesmas linhas, vencimento e totais que as specs atuais de `Importers::NubankCard` e `Importers::XpCard` esperam.

---

### P1: Limite de tempo de regex ⭐ MVP

**User Story**: Como usuário, quero que um padrão mal escrito nunca trave a importação, mesmo que eu mesmo o tenha cadastrado errado.

**Why P1**: é a Key decision 5 — sem ela, um único formato ruim derruba o worker de todo mundo.

**Acceptance Criteria**:

1. The system SHALL configurar `Regexp.timeout = 2` (segundos) globalmente, valendo pra toda regex do processo, não só pras de `ImportFormat`.
2. IF a interpretação de um arquivo (job ou prévia) estoura o limite de tempo de alguma regex do `ImportFormat` THEN o sistema SHALL marcar o `Import` `failed` (ou a prévia 422) com "Padrão do formato demorou demais para ler o arquivo" e zero transações.

**Independent Test**: cadastrar um `line_pattern` com backtracking catastrófico conhecido e ver o `Import` terminar `failed` com a mensagem de timeout em vez de travar o worker.

---

### P1: Conta usa um formato de importação ⭐ MVP

**User Story**: Como usuário, quero escolher entre os meus formatos cadastrados ao criar uma conta, no lugar de um tipo fixo.

**Why P1**: Key decision 4 — é o vínculo que o `Import` usa pra saber como ler o arquivo.

**Acceptance Criteria**:

1. WHEN o usuário envia `POST /accounts` com `name` não vazio e `import_format_id` de um formato do próprio usuário THEN o sistema SHALL gravar a `Account` e redirecionar (302) para `/accounts`.
2. IF `import_format_id` está em branco THEN o sistema SHALL responder 422 com erro no campo `import_format_id` e SHALL não gravar.
3. IF `import_format_id` pertence a outro usuário ou não existe THEN o sistema SHALL responder 404 e SHALL não gravar (mesma convenção de `account_id` em `imports/spec.md`, IMP-06, e de `category_id` em `category_rules`).
4. The system SHALL listar em `/accounts/new` os formatos do usuário da sessão, ordenados por nome, como opções do campo.
5. IF `PATCH /accounts/:id` traz `import_format_id` THEN o sistema SHALL manter o valor original (mesma regra de `kind` hoje).
6. The system SHALL não exibir o campo de formato no formulário de edição.
7. WHEN um `Import` é processado THEN o sistema SHALL usar o `ImportFormat` da `Account` dele.

**Independent Test**: criar uma conta escolhendo "Cartão XP" entre os formatos e ver o rótulo do formato na listagem de contas.

---

### P2: Testar um formato com um arquivo de amostra

**User Story**: Como usuário, quero enviar um arquivo de amostra na tela do formato e ver o resultado antes de confiar nele numa importação de verdade.

**Why P2**: reduz o risco de errar um padrão, mas o cadastro funciona sem a prévia (o `Import` real já mostra o mesmo erro).

**Acceptance Criteria**:

1. WHEN o usuário envia `POST /import_formats/:id/preview` com um arquivo reconhecido pelo formato THEN o sistema SHALL responder 200 com uma tabela das linhas extraídas (data, descrição, valor, mês de referência), o vencimento (se houver) e os totais impresso e conferido (se houver), sem gravar `Import`, `Transaction` nem o arquivo.
2. IF o arquivo não é reconhecido, tem uma linha ilegível, ou estoura o limite de tempo THEN o sistema SHALL responder 422 com a mesma mensagem que um `Import` real mostraria, sem gravar nada.
3. IF nenhum arquivo é enviado, a extensão não é `.csv`/`.pdf`, ou o arquivo tem mais de 5 MB THEN o sistema SHALL responder 422 com as mesmas mensagens de `Import` (`IMP-03`-`IMP-05`), sem gravar nada.
4. The system SHALL rodar a prévia com o `ImportFormat` já salvo, nunca com valores do formulário ainda não salvos.

**Independent Test**: editar o formato "Cartão XP", enviar `xp_card.pdf` na prévia e ver a tabela de linhas sem criar nenhum `Import`.

---

## Edge Cases

- IF um `ImportFormat` `pdf` não tem `printed_total_pattern` THEN o sistema SHALL gravar `total_mismatch_cents` como `nil` e não comparar total nenhum.
- IF um `ImportFormat` `csv` não tem `identifier_column` e o CSV tem linhas idênticas THEN o sistema SHALL gravar as duas (sem `external_id`, sem deduplicação por linha).
- WHEN o mesmo padrão (`section_pattern`, `due_date_pattern`) casa mais de uma vez no texto THEN o sistema SHALL usar a primeira ocorrência (mesma regra de hoje pra vencimento e seção).
- IF `name` de dois `ImportFormat` do mesmo usuário difere só por maiúsculas/minúsculas THEN o sistema SHALL recusar o segundo (AC 2 da primeira User Story).

## Implicit-Requirement Sweep

- Input validation & bounds: Cadastrar AC 2-9; Prévia AC 3 (tamanho/extensão do arquivo).
- Failure / partial-failure states: Importar CSV AC 2-3; Importar PDF AC 1-2, 4-5; Limite de tempo AC 2; nenhuma `Transaction` sobrevive a um `Import` `failed` (herdado de `imports/spec.md`, IMP-14, inalterado).
- Idempotency / retry / duplicate handling: N/A nesta feature — a deduplicação (`external_id`, fatura única) já é de `imports/spec.md` (IMP-24-30) e não muda; Importar CSV AC 4 só define de onde vem `external_id`.
- Auth boundaries & rate limits: Cadastrar AC 14 (404 de outro usuário); Conta AC 3 (`import_format_id` de outro usuário, 404). Rate limit N/A porque upload já limitado a 5 MB e um usuário por conjunto de dados (AD-005).
- Concurrency / ordering: N/A nesta feature — concorrência de `Import` da mesma fatura já é de `imports/spec.md` (IMP-30) e não muda.
- Data lifecycle / expiry: Cadastrar AC 12-13 (apagar formato em uso).
- Observability: N/A because o log de erro inesperado do job já existe em `Imports::Process` (IMP-12) e não muda.
- External-dependency failure: Limite de tempo AC 2 (regex do usuário); `pdftotext` ausente continua coberto por `imports/spec.md` (IMP-12), inalterado.
- State-transition integrity: N/A nesta feature — as transições de `Import` (`pending`/`processing`/`completed`/`failed`) já são de `imports/spec.md` (IMP-14) e não mudam.

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| FMT-01 | P1: Cadastrar - AC 1 | T1 | Verified |
| FMT-02 | P1: Cadastrar - AC 2 | T1 | Verified |
| FMT-03 | P1: Cadastrar - AC 3 | T1 | Verified |
| FMT-04 | P1: Cadastrar - AC 4 | T1 | Verified |
| FMT-05 | P1: Cadastrar - AC 5 | T2 | Verified |
| FMT-06 | P1: Cadastrar - AC 6 | T2 | Verified |
| FMT-07 | P1: Cadastrar - AC 7 | T2 | Verified |
| FMT-08 | P1: Cadastrar - AC 8 | T2 | Verified |
| FMT-09 | P1: Cadastrar - AC 9 | T1 | Verified |
| FMT-10 | P1: Cadastrar - AC 10 | T1 | Verified |
| FMT-11 | P1: Cadastrar - AC 11 | T4 | Verified |
| FMT-12 | P1: Cadastrar - AC 12 | T4 | Verified |
| FMT-13 | P1: Cadastrar - AC 13 | T4 | Verified |
| FMT-14 | P1: Cadastrar - AC 14 | T4 | Verified |
| FMT-15 | P1: Padrões no cadastro - AC 1 | T3 | Verified |
| FMT-16 | P1: Padrões no cadastro - AC 2 | T3 | Verified |
| FMT-17 | P1: Padrões no cadastro - AC 3 | T3 | Verified |
| FMT-18 | P1: Padrões no cadastro - AC 4 | T3 | Verified |
| FMT-19 | P1: Importar CSV - AC 1 | T8 | Verified |
| FMT-20 | P1: Importar CSV - AC 2 | T8 | Verified |
| FMT-21 | P1: Importar CSV - AC 3 | T8 | Verified |
| FMT-22 | P1: Importar CSV - AC 4 | T8 | Verified |
| FMT-23 | P1: Importar CSV - AC 5 | T8 | Verified |
| FMT-24 | P1: Importar PDF - AC 1 | T9 | Verified |
| FMT-25 | P1: Importar PDF - AC 2 | T9 | Verified |
| FMT-26 | P1: Importar PDF - AC 3 | T9 | Verified |
| FMT-27 | P1: Importar PDF - AC 4 | T9 | Verified |
| FMT-28 | P1: Importar PDF - AC 5 | T9 | Verified |
| FMT-29 | P1: Importar PDF - AC 6 | T9 | Verified |
| FMT-30 | P1: Importar PDF - AC 7 | T9 | Verified |
| FMT-31 | P1: Importar PDF - AC 8 | T9 | Verified |
| FMT-32 | P1: Importar PDF - AC 9 | T9 | Verified |
| FMT-33 | P1: Importar PDF - AC 10 | T9 | Verified |
| FMT-34 | P1: Limite de tempo - AC 1 | T10 | Verified |
| FMT-35 | P1: Limite de tempo - AC 2 | T10 | Verified |
| FMT-36 | P1: Conta usa formato - AC 1 | T6 | Verified |
| FMT-37 | P1: Conta usa formato - AC 2 | T6 | Verified |
| FMT-38 | P1: Conta usa formato - AC 3 | T6 | Verified |
| FMT-39 | P1: Conta usa formato - AC 4 | T6 | Verified |
| FMT-40 | P1: Conta usa formato - AC 5 | T5 | Verified |
| FMT-41 | P1: Conta usa formato - AC 6 | T6 | Verified |
| FMT-42 | P1: Conta usa formato - AC 7 | T10 | Verified |
| FMT-43 | P2: Prévia - AC 1 | T11 | Verified |
| FMT-44 | P2: Prévia - AC 2 | T11 | Verified |
| FMT-45 | P2: Prévia - AC 3 | T11 | Verified |
| FMT-46 | P2: Prévia - AC 4 | T11 | Verified |
| FMT-47 | Edge Cases - sem printed_total_pattern | T9 | Verified |
| FMT-48 | Edge Cases - CSV sem identifier_column | T8 | Verified |
| FMT-49 | Edge Cases - primeira ocorrência de padrão | T9 | Verified |
| FMT-50 | Edge Cases - nome duplicado sem diferenciar maiúsculas | T1 | Verified |

**ID format:** `FMT-[NUMBER]`

**Status values:** Pending → In Design → In Tasks → Implementing → Verified

**Coverage:** 50 total, 50 mapped to tasks (T1-T11), 0 unmapped

---

## Success Criteria

- [x] As 3 amostras anonimizadas (`nubank_checking.csv`, `nubank_card.pdf`, `xp_card.pdf`) importam como `completed` pelos formatos padrão, com contagens e totais idênticos aos de hoje (`process_spec.rb`, `csv_spec.rb`, `pdf_spec.rb`).
- [x] Um `ImportFormat` CSV novo, cadastrado na tela, importa um arquivo de amostra sem nenhuma mudança de código (`import_formats_spec.rb`: `POST /import_formats` cria o formato, `POST .../preview` importa uma amostra por ele — mesmo código genérico dos 3 padrões, sem caminho especial por banco).
- [x] Nenhuma regex cadastrada consegue travar o `ImportJob` além de 2 segundos (`regexp_timeout_spec.rb`, `process_spec.rb` "fails when a format's pattern times out").
