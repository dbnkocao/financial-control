# Import Format AI Specification

Fonte: `.design/formato-com-ia.md` (confirmado por Daniel, 2026-11-09) › todas as slices (Import, ImportFormats::Generation, Imports::Process). Depende de: imports (`Import`, `Imports::Process`, `ImportJob`), import_formats (`ImportFormat`, `Importers::*`, `DefaultImportFormats`), accounts, telemetry (AD-014). Mantém as Key decisions 1 e 5 de `.design/formatos-de-importacao.md`.

## Problem Statement

Para um banco novo, Daniel escreve à mão as regex de um `ImportFormat`, testa na prévia, repete, cria a `Account` e só então importa: três telas e um ciclo de tentativa e erro. Um modelo de linguagem consegue propor esse formato a partir do próprio arquivo. O motivo é aprender e demonstrar integração com LLM em Rails (RubyLLM), não uma dor medida.

## Goals

- [ ] Com um modelo configurado, os três fixtures (`nubank_checking.csv`, `nubank_card.pdf`, `xp_card.pdf`), importados pela opção de IA por um usuário sem os formatos padrão, terminam `completed` com as mesmas linhas e totais dos formatos padrão.
- [ ] Um arquivo de banco fora dos padrões importa sem ninguém escrever regex.
- [ ] Cada chamada ao modelo gera um evento de telemetria comparável no Grafana.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Reconhecer o arquivo com um formato que já existe | outra funcionalidade; escolher a IA significa dizer que o banco é novo |
| Tela de revisão ou confirmação da proposta | o resultado é `completed` ou `failed`; corrigir é editar o formato depois ou importar de novo |
| Escolher o modelo na tela | o modelo vem só da configuração da app |
| Guardar a conversa com o modelo em tabela (`acts_as_chat`) | o evento de telemetria basta para comparar modelos |
| A IA ler as transações diretamente, sem formato | o padrão é o que reimporta os próximos arquivos sem IA |
| Mascarar dados antes de enviar ao provedor | para não mandar nada para fora, use um modelo local (Ollama) |
| Coluna nova em `import_formats` | Unchanged no design |
| Teste E2E do fluxo com IA | chamaria um provedor real; o servidor E2E roda sem modelo |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | --------------- | --------- | ---------- |
| Status enquanto a IA trabalha | `processing`, com o label "Gerando formato com IA" quando o `Import` não tem conta; nenhum valor novo no enum | default do design (Import, open 1) | y |
| Dono de um `Import` com conta | `user_id` vem sempre de `Current.user`; `account_id` é buscado em `Current.user.accounts` | default do design (Import, open 2) | y |
| Instruções ao modelo | vocabulário a partir das dicas `import_formats.hints.*` (a legenda da tela de formato) e os formatos padrão do mesmo `file_type` como exemplos | default do design (Generation, open 1) | y |
| Modelo fora do registro do RubyLLM | `IMPORT_FORMAT_AI_PROVIDER` opcional; quando definido, o chat é criado com esse provider e `assume_model_exists: true` | default do design (Generation, open 2) | y |
| PDF cujo `printed_total_pattern` não casa com o texto | falha de tentativa "O formato precisa do padrão de total da fatura" | sem total impresso lido, não há como conferir (Key decision 3); mesma mensagem do padrão ausente | n |
| Resposta que não é JSON objeto | falha de tentativa "Resposta do modelo fora do formato esperado" | o design pede falha de tentativa mas não dá o texto | n |
| Campos desconhecidos na resposta | ignorados; só os campos do vocabulário são lidos | `file_type`, `name` e `user_id` nunca vêm do modelo | n |
| Nome tomado entre o upload e o fim | detectado no salvamento (validação ou índice único `lower(name)`) | o `Generation` valida o formato ignorando o erro de `name`; a corrida é tratada uma vez, no Process | n |
| Erros do provedor que encerram na hora | `RubyLLM::ConfigurationError`, `ModelNotFoundError` (modelo fora do registro sem `IMPORT_FORMAT_AI_PROVIDER`), `UnauthorizedError`, `ForbiddenError`, `PaymentRequiredError`, `ContextLengthExceededError` | erros que outra tentativa não resolve; os transitórios o RubyLLM já retenta; os demais caem em "Erro inesperado ao processar o arquivo" | n |
| Corte do texto enviado | 30 KB em bytes (`30.kilobytes`), sem quebrar caractere UTF-8 | Key decision 6 | y |
| Nome dos campos de tokens no evento (SPEC_DEVIATION, descoberto em T4) | `usage: { input:, output: }` em vez de `input_tokens`/`output_tokens` | `config.filter_parameters` tem `:token`, e o `Rails.event` troca por `[FILTERED]` toda chave do payload que contém "token"; mudar o filtro global enfraqueceria o mascaramento de segredos | n |
| Versão da gem | `ruby_llm` 2.1.1, fixada | 2.2.x saiu nesta semana (2.2.2 em 2026-11-15); a 2.1.1 tem um mês | n |
| Backfill de `imports.user_id` | `user_id` vem de `accounts.user_id` nas linhas existentes | design (tabela `imports`) | y |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Importar um banco novo com a opção de IA ⭐ MVP

**User Story**: Como usuário, quero enviar o arquivo de um banco novo pela opção "Nova conta com IA" para que o app crie o formato e a conta sem eu escrever regex.

**Why P1**: é a porta do design (Key decision 2) e a entrada de todo o fluxo.

**Acceptance Criteria**:

1. IFA-01: WHERE nenhum modelo está configurado (`IMPORT_FORMAT_AI_MODEL` vazio), the system SHALL render `GET /imports/new` sem a opção "Nova conta com IA" e sem o campo "Nome da conta".
2. IFA-02: IF um `POST /imports` traz `new_account_name` sem modelo configurado THEN the system SHALL responder 422, não gravar nenhum `Import` e mostrar no campo o erro "Importação com IA indisponível: nenhum modelo configurado".
3. IFA-03: WHERE um modelo está configurado, the system SHALL render em `GET /imports/new` um seletor "Origem" com as opções "Conta existente" e "Nova conta com IA". "Nova conta com IA" mostra o campo "Nome da conta" no lugar do seletor de conta.
4. IFA-04: WHERE um modelo está configurado e o usuário não tem nenhuma conta, the system SHALL render em `GET /imports/new` o formulário só com "Nova conta com IA" e "Nome da conta", em vez do estado vazio "Cadastre uma conta antes de importar".
5. IFA-05: IF `new_account_name` chega em branco (ou só com espaços) THEN the system SHALL responder 422, não gravar nenhum `Import` e mostrar no campo "Nome da conta" o erro "não pode ficar em branco".
6. IFA-06: IF `new_account_name` é igual, sem diferenciar maiúsculas e depois de tirar os espaços das pontas, ao nome de uma `Account` ou de um `ImportFormat` do usuário da sessão THEN the system SHALL responder 422, não gravar nenhum `Import`, não enfileirar `ImportJob` e mostrar no campo o erro "Nome já em uso".
7. IFA-07: WHEN o usuário envia `POST /imports` com arquivo válido e `new_account_name` livre, com modelo configurado THEN the system SHALL gravar um `Import` `pending` com `user_id` do usuário da sessão, `account_id` nulo e `new_account_name` sem espaços nas pontas, enfileirar `ImportJob` e redirecionar (302) para `/imports/:id`.
8. IFA-08: IF o arquivo enviado pela opção de IA não é `.csv` nem `.pdf`, ou passa de 5 MB THEN the system SHALL responder 422 com o erro de arquivo de hoje ("Envie um arquivo .csv ou .pdf" / "Arquivo maior que 5 MB").
9. IFA-09: WHEN o usuário envia `POST /imports` com `account_id` de uma conta dele THEN the system SHALL gravar o `Import` com essa conta e `user_id` do usuário da sessão, como hoje (302 para `/imports/:id`).
10. IFA-10: IF `account_id` é de uma conta de outro usuário THEN the system SHALL responder 404 e não gravar nenhum `Import`.
11. IFA-11: The system SHALL exigir `user_id` em todo `Import` (NOT NULL + FK para `users`). Todo `Import` existente recebe o `user_id` da sua conta na migração.

**Independent Test**: com `IMPORT_FORMAT_AI_MODEL` definido, enviar um CSV pela opção de IA e ver o redirect para a página do `Import` `pending` sem conta.

---

### P1: Ver e apagar `Import` sem conta ⭐ MVP

**User Story**: Como usuário, quero ver e apagar um `Import` de IA que falhou, mesmo sem conta, para reenviar depois.

**Why P1**: um `Import` de IA que falhou nunca terá conta e precisa aparecer (Key decision 2).

**Acceptance Criteria**:

1. IFA-12: WHEN o usuário abre `GET /imports` THEN the system SHALL listar todos os `Import` dele, com ou sem conta, e nenhum de outro usuário. Na coluna "Conta" vai o nome da conta ou, sem conta, o `new_account_name`.
2. IFA-13: WHEN o usuário abre `GET /imports/:id` de um `Import` dele sem conta THEN the system SHALL responder 200 com o status do `Import`.
3. IFA-14: WHILE um `Import` sem conta está `processing`, the system SHALL mostrar o status "Gerando formato com IA"; um `Import` com conta em `processing` continua "Processando".
4. IFA-15: IF o usuário pede `GET /imports/:id` ou `DELETE /imports/:id` de um `Import` de outro usuário (com ou sem conta) THEN the system SHALL responder 404 sem ler nem apagar nada.
5. IFA-16: WHEN o usuário pede `DELETE /imports/:id` de um `Import` dele sem conta em `failed` THEN the system SHALL apagá-lo e redirecionar (303) para `/imports` com o aviso "Importação apagada".

**Independent Test**: criar um `Import` `failed` sem conta e ver a linha com o `new_account_name` em `/imports`, depois apagá-lo.

---

### P1: Gerar o formato com o modelo ⭐ MVP

**User Story**: Como usuário, quero que o modelo proponha um `ImportFormat` e que o app só o aceite se ele ler o arquivo inteiro e conferir o total.

**Why P1**: é o núcleo da feature (Key decisions 1, 3, 4, 6, 7).

**Acceptance Criteria**:

1. IFA-17: The system SHALL pedir ao modelo, com saída estruturada (schema JSON), só os campos do vocabulário de `ImportFormat` do `file_type` do arquivo: `csv_header`, `date_column`, `amount_column`, `description_column`, `identifier_column`, `date_format`, `amount_format` e `sign` no CSV; `identification_text`, `due_date_pattern`, `section_pattern`, `candidate_pattern`, `line_pattern`, `printed_total_pattern`, `total_excluded_prefix`, `date_format`, `amount_format` e `sign` no PDF. `amount_format` e `sign` são restritos aos valores das enums.
2. IFA-18: The system SHALL tirar `file_type` da extensão do arquivo e `name` do `new_account_name`, nunca da resposta do modelo.
3. IFA-19: The system SHALL enviar ao modelo o texto do arquivo (o texto de `PdfText` no PDF, o conteúdo cru no CSV), cortado nos primeiros 30 KB.
4. IFA-20: The system SHALL usar o modelo de `IMPORT_FORMAT_AI_MODEL` e, quando `IMPORT_FORMAT_AI_PROVIDER` está definido, esse provider com `assume_model_exists: true`.
5. IFA-21: The system SHALL incluir nas instruções ao modelo as dicas de cada campo (`import_formats.hints.*`) e os formatos padrão (`DefaultImportFormats::DEFINITIONS`) do mesmo `file_type` como exemplos.
6. IFA-22: WHEN uma resposta gera um formato válido que lê o arquivo, com ao menos uma linha e (no PDF) total lido igual ao impresso THEN the system SHALL aceitar esse formato não salvo junto com o resultado da leitura.
7. IFA-23: IF a resposta não é um objeto JSON THEN the system SHALL contar uma tentativa falha com a mensagem "Resposta do modelo fora do formato esperado".
8. IFA-24: IF o formato da resposta não passa nas validações de `ImportFormat` (regex que não compila, grupo obrigatório ausente, valor fora das enums, campo obrigatório vazio), sem contar a de `name` THEN the system SHALL contar uma tentativa falha com as mensagens completas da validação (`errors.full_messages`, unidas por "; ").
9. IFA-25: IF a leitura do arquivo com o formato levanta `UnrecognizedFile`, `UnreadableLine` ou `Regexp::TimeoutError` THEN the system SHALL contar uma tentativa falha com a mensagem de `Importers::FailureMessage` para o nome pedido.
10. IFA-26: IF o arquivo é PDF e o formato não tem `printed_total_pattern`, ou esse padrão não encontra o total no texto THEN the system SHALL contar uma tentativa falha com "O formato precisa do padrão de total da fatura".
11. IFA-27: IF o total lido difere do impresso THEN the system SHALL contar uma tentativa falha com "Total lido R$ X difere do impresso R$ Y", com X e Y em reais no formato pt-BR (ex.: "R$ 1.234,56"); WHEN nenhuma das tentativas casa o total THEN the system SHALL aceitar o último formato que só falhou pela diferença, gravando a diferença em `total_mismatch_cents` (aviso no card da importação).
12. IFA-28: IF a leitura não produz nenhuma linha THEN the system SHALL contar uma tentativa falha com "Nenhuma transação encontrada no arquivo".
13. IFA-29: WHEN uma tentativa falha e ainda não houve três chamadas THEN the system SHALL fazer uma nova chamada na mesma conversa, enviando a mensagem da falha.
14. IFA-30: IF três chamadas falham THEN the system SHALL parar, sem quarta chamada, e falhar a geração com a mensagem da última falha.
15. IFA-31: IF o provedor levanta erro de configuração, credencial (401/403), pagamento ou contexto excedido THEN the system SHALL parar sem nova chamada e falhar a geração com "Não foi possível usar o modelo <modelo>: <mensagem do erro>".
16. IFA-32: WHEN cada chamada ao modelo termina THEN the system SHALL emitir o evento `import_format_generation.attempt` com `model`, `attempt` (1 a 3), `result` (`accepted`, `rejected` ou `provider_error`), `error` (a mensagem, ou nulo se aceito) e `usage` com `input` e `output`, os tokens de entrada e saída (nulos se o provedor não informar).

**Independent Test**: com um chat falso que responde o formato padrão "Cartão XP", gerar a partir de `xp_card.pdf` e ver aceito com as mesmas linhas e total dos formatos padrão.

---

### P1: Gravar formato, conta e transações juntos ⭐ MVP

**User Story**: Como usuário, quero que um formato aceito vire conta e transações de uma vez, e que uma falha não deixe nada pela metade.

**Why P1**: Key decision 5.

**Acceptance Criteria**:

1. IFA-33: WHEN o job processa um `Import` com conta THEN the system SHALL seguir o caminho atual sem chamar o modelo.
2. IFA-34: WHEN a geração é aceita THEN the system SHALL criar, numa única transação de banco, um `ImportFormat` e uma `Account` do usuário com nome `new_account_name`, a conta usando esse formato. Na mesma transação, liga o `Import` à conta, grava `statement_due_on` e insere as transações com as regras de categoria do usuário. O `Import` termina `completed`, com `imported_count` e `skipped_count` contados como no caminho com conta (linhas com `external_id` repetido no arquivo contam como já existentes).
3. IFA-35: IF a geração falha THEN the system SHALL marcar o `Import` `failed` com a mensagem da geração, sem criar `ImportFormat`, `Account` nem `Transaction`, e com `account_id` e `statement_due_on` nulos.
4. IFA-36: IF o nome já foi tomado por uma `Account` ou um `ImportFormat` do usuário entre o upload e o fim THEN the system SHALL desfazer tudo (nenhum formato, conta nem transação novos) e marcar o `Import` `failed` com "Nome já em uso".
5. IFA-37: IF um erro inesperado acontece durante a gravação THEN the system SHALL desfazer tudo e marcar o `Import` `failed` com "Erro inesperado ao processar o arquivo".
6. IFA-38: WHEN o `Import` sem conta começa e termina THEN the system SHALL transmitir o status pelo broadcast Turbo atual (`imports/_import`).

**Independent Test**: com uma geração falsa aceita a partir de `nubank_checking.csv`, rodar o job e ver formato, conta e transações criados, e o `Import` `completed`.

---

## Edge Cases

- IF um `Import` sem conta é apagado THEN the system SHALL apagá-lo sem tocar em contas (IFA-16).
- WHEN o arquivo passa de 30 KB THEN the system SHALL enviar só os primeiros 30 KB e ler o arquivo inteiro com o formato proposto (IFA-19, IFA-22).

## Implicit-requirement dimensions

| Dimension | Coverage |
| --------- | -------- |
| Input validation & bounds | IFA-05, IFA-06, IFA-08, IFA-19 |
| Failure / partial-failure states | IFA-23..IFA-31, IFA-35..IFA-37 |
| Idempotency / retry / duplicate handling | IFA-29, IFA-30; dedup de fatura e CSV não se aplica no primeiro import de uma conta nova |
| Auth boundaries & rate limits | IFA-10, IFA-15, IFA-07 (dono); rate limit N/A because o RubyLLM já retenta 429 e o app é de um usuário local |
| Concurrency / ordering | IFA-36 |
| Data lifecycle / expiry | IFA-16; N/A além disso because nada novo expira |
| Observability | IFA-32 |
| External-dependency failure | IFA-31, IFA-37 |
| State-transition integrity | IFA-14, IFA-35 (só `processing` → `completed`/`failed`, pelas guardas atuais de `Import`) |

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| IFA-01 | P1: Importar com IA | T3 | Verified |
| IFA-02 | P1: Importar com IA | T3 | Verified |
| IFA-03 | P1: Importar com IA | T3 | Verified |
| IFA-04 | P1: Importar com IA | T3 | Verified |
| IFA-05 | P1: Importar com IA | T3 | Verified |
| IFA-06 | P1: Importar com IA | T3 | Verified |
| IFA-07 | P1: Importar com IA | T3 | Verified |
| IFA-08 | P1: Importar com IA | T3 | Verified |
| IFA-09 | P1: Importar com IA | T3 | Verified |
| IFA-10 | P1: Importar com IA | T3 | Verified |
| IFA-11 | P1: Importar com IA | T2 | Verified |
| IFA-12 | P1: Ver e apagar | T3 | Verified |
| IFA-13 | P1: Ver e apagar | T3 | Verified |
| IFA-14 | P1: Ver e apagar | T3 | Verified |
| IFA-15 | P1: Ver e apagar | T3 | Verified |
| IFA-16 | P1: Ver e apagar | T3 | Verified |
| IFA-17 | P1: Gerar o formato | T4 | Verified |
| IFA-18 | P1: Gerar o formato | T4 | Verified |
| IFA-19 | P1: Gerar o formato | T4 | Verified |
| IFA-20 | P1: Gerar o formato | T1, T4 | Verified |
| IFA-21 | P1: Gerar o formato | T4 | Verified |
| IFA-22 | P1: Gerar o formato | T4 | Verified |
| IFA-23 | P1: Gerar o formato | T4 | Verified |
| IFA-24 | P1: Gerar o formato | T4 | Verified |
| IFA-25 | P1: Gerar o formato | T4 | Verified |
| IFA-26 | P1: Gerar o formato | T4 | Verified |
| IFA-27 | P1: Gerar o formato | T4 | Verified |
| IFA-28 | P1: Gerar o formato | T4 | Verified |
| IFA-29 | P1: Gerar o formato | T4 | Verified |
| IFA-30 | P1: Gerar o formato | T4 | Verified |
| IFA-31 | P1: Gerar o formato | T4 | Verified |
| IFA-32 | P1: Gerar o formato | T4 | Verified |
| IFA-33 | P1: Gravar juntos | T5 | Verified |
| IFA-34 | P1: Gravar juntos | T5 | Verified |
| IFA-35 | P1: Gravar juntos | T5 | Verified |
| IFA-36 | P1: Gravar juntos | T5 | Verified |
| IFA-37 | P1: Gravar juntos | T5 | Verified |
| IFA-38 | P1: Gravar juntos | T5 | Verified |

**Coverage:** 38 total, 38 mapped to tasks, 0 unmapped.

---

## Success Criteria

- [ ] Os três fixtures, por um chat falso que responde os formatos padrão, produzem as mesmas linhas e totais (spec automatizado).
- [ ] Com um modelo real, os três fixtures terminam `completed` pela opção de IA (verificação manual, fora do CI).
- [ ] Os eventos `import_format_generation.attempt` aparecem em `log/telemetry/*.jsonl`.
