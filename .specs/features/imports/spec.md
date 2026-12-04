# Imports Specification

Fonte: `.design/controle-de-gastos.md` › Import + Key decisions 1-4 e 7. Slice 4 de 6. Depende de: accounts, categories (model `CategoryRule`).

## Problem Statement

São ~100 transações por mês em 3 arquivos (CSV da conta Nubank, PDF da fatura Nubank, PDF da fatura XP); digitar não se sustenta. O `Import` recebe o arquivo, processa em job Solid Queue com o importador do `kind` da conta e grava transações normalizadas, já categorizadas por regra, tudo ou nada. É a porta difícil de reabrir: convenção de valor (AD-001), mês de referência (AD-002), atomicidade e deduplicação (AD-003), importador por `kind` (AD-004).

## Goals

- [ ] Importar as 3 fontes de um mês leva menos de 5 minutos de interação (meta do design: mês completo, importação + categorização, em até 30 minutos).
- [ ] Zero transações duplicadas ao reimportar um CSV com período sobreposto ou a mesma fatura.
- [ ] Zero `Import` `failed` com transações gravadas.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| PDF protegido por senha ou escaneado (imagem) | amostras são texto extraível |
| Conta Itaú, conta XP | novo `kind` + importador depois (AD-004) |
| Tabela de staging com linhas brutas | reimportar é apagar o `Import` e reenviar (AD-003) |
| Deduplicação por linha na fatura | duas compras iguais no mesmo dia são legítimas (AD-003) |
| Informar o mês da fatura no upload | os dois layouts trazem o vencimento em texto |
| Editar uma transação importada (valor, data, descrição) | não pedido; corrigir é reimportar |
| Categorização por IA | fora do curso e do prazo |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Extração de texto do PDF | `pdftotext -layout` (poppler) como dependência de sistema | default do design (open item 1); extraiu as duas amostras linha a linha; biblioteca Ruby pura não foi testada | n |
| Conferência do total da fatura | soma das compras interpretadas comparada ao total de compras impresso; se divergir, `completed` com a diferença exibida, sem falhar | default do design (open item 2); troca para falhar quando os parsers estabilizarem | n |
| Onde guardar a diferença do total | nova coluna `imports.total_mismatch_cents` (bigint, nula = sem divergência ou sem conferência) | o design pede exibir a diferença mas a tabela `imports` não tem coluna para isso | n |
| Qual total cada layout imprime | Nubank: "Total de compras de todos os cartões" comparado às compras sem IOF; XP: "Despesas até a emissão desta fatura" comparado à soma dos valores positivos | conferido nas amostras reais de 2026-09: os totais impresso e interpretado bateram nas duas faturas | n |
| Tipo e tamanho do arquivo | aceita `.csv` e `.pdf` até 5 MB; outro tipo ou maior → 422 no upload | default do design (open item 3) | n |
| Mensagem de linha não interpretável | "Linha <n> não pôde ser lida: <texto da linha, até 80 caracteres>" | design pede "mensagem de erro" sem texto; número e trecho da linha deixam o erro acionável | n |
| Erro inesperado no job (exceção, `pdftotext` ausente) | `Import` `failed` com "Erro inesperado ao processar o arquivo", zero transações, erro registrado no log; sem retry automático | um `Import` não pode ficar preso em `processing`; reenviar é barato | n |
| Apagar `Import` em `pending`/`processing` | recusado: redirect para `/imports/:id` com "Aguarde o processamento terminar" | evita apagar enquanto o job grava | n |
| `Import` preso em `pending`/`processing` (worker morreu no meio do job) | job recorrente (`FailStaleImportsJob`, a cada 5 min) marca como `failed` com "Processamento interrompido. Envie o arquivo de novo." os imports sem atualização há mais de 30 min, e notifica o usuário | sem isso o `Import` fica preso para sempre e não pode ser apagado; visto em 2026-12-02 quando o banco caiu e o Solid Queue registrou `ProcessPrunedError` | y |
| Detecção de parcela | descrição contém `Parcela <n>/<m>` (sem diferenciar maiúsculas), formato lido na amostra XP | é o único formato visto nas amostras | n |
| Dedução do ano no PDF Nubank (datas "DD MMM") | ano do vencimento; se a data resultante ficar depois do vencimento, ano anterior | regra geral para "fatura de janeiro com compras de dezembro" | n |
| Unicidade de fatura no banco | índice único parcial em `imports (account_id, statement_due_on) WHERE status = 'completed'` | garante AD-003 mesmo com dois jobs simultâneos | n |
| Unicidade de `external_id` no banco | índice único em `transactions (account_id, external_id)` onde `external_id` não é nulo | garante AD-003 mesmo com dois jobs simultâneos | n |
| Contas corrente têm `statement_due_on` | sempre nulo para `nubank_checking` | design | y |
| Atualização da página `/imports/:id` | Turbo Stream por broadcast a cada mudança de status | design | y |
| Ordem de `/imports` | por data de criação, mais recente primeiro | lista de histórico | n |
| Status do redirect depois de apagar | 303 `see_other`, não 302 | redirect depois de `DELETE` precisa de 303 para o navegador/Turbo seguir com `GET`; mesmo critério de AUTH-08, ACCT-10 e CAT-09; corrigido no Execute do T16 | n |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Enviar arquivo ⭐ MVP

**User Story**: Como usuário, quero enviar o extrato ou a fatura de uma conta e acompanhar o processamento sem recarregar a página.

**Why P1**: é a entrada de todo dado do app.

**Acceptance Criteria**:

1. WHILE o usuário não tem nenhuma `Account`, WHEN ele abre `/imports/new` THEN o sistema SHALL mostrar a chamada "Cadastre uma conta antes de importar" com link para `/accounts/new` e SHALL não mostrar o formulário de upload.
2. WHEN o usuário envia `POST /imports` com `account_id` próprio e arquivo `.csv` ou `.pdf` de até 5 MB THEN o sistema SHALL gravar um `Import` `pending` com o arquivo anexado, enfileirar o job e redirecionar (302) para `/imports/:id`.
3. IF o arquivo não tem extensão `.csv` ou `.pdf` THEN o sistema SHALL responder 422 com "Envie um arquivo .csv ou .pdf" e SHALL não gravar `Import`.
4. IF o arquivo tem mais de 5 MB THEN o sistema SHALL responder 422 com "Arquivo maior que 5 MB" e SHALL não gravar `Import`.
5. IF nenhum arquivo é enviado THEN o sistema SHALL responder 422 com "Selecione um arquivo" no campo arquivo e SHALL não gravar `Import`.
6. IF `account_id` pertence a outro usuário THEN o sistema SHALL responder 404 e SHALL não gravar `Import`.
7. WHEN o job começa a processar um `Import` `pending` THEN o sistema SHALL mudar o status para `processing`.
8. WHEN o status de um `Import` muda THEN o sistema SHALL enviar um Turbo Stream que atualiza status, contagens e mensagem em `/imports/:id` sem recarregar a página.

**Independent Test**: enviar o CSV anonimizado e ver a página passar de "Pendente" a "Concluído" sozinha.

---

### P1: Tudo ou nada ⭐ MVP

**User Story**: Como usuário, quero que um arquivo com problema não grave nada, para nunca ter um mês pela metade.

**Why P1**: um mês pela metade dá relatório errado sem aviso (AD-003).

**Acceptance Criteria**:

1. WHEN todas as linhas do arquivo são interpretadas e gravadas THEN o sistema SHALL marcar o `Import` `completed` com `imported_count` e `skipped_count`.
2. IF o arquivo não é reconhecido pelo importador do `kind` da conta (ex.: fatura XP numa conta `nubank_card`, CSV numa conta de cartão, PDF sem texto) THEN o sistema SHALL marcar o `Import` `failed` com "Arquivo não reconhecido como <rótulo do kind>" e zero transações.
3. IF uma linha de transação do arquivo não é interpretável THEN o sistema SHALL marcar o `Import` `failed` com "Linha <n> não pôde ser lida: <trecho>" e zero transações.
4. IF o job levanta um erro inesperado THEN o sistema SHALL marcar o `Import` `failed` com "Erro inesperado ao processar o arquivo", zero transações, e SHALL registrar no log o id do `Import` e a classe do erro.
5. The system SHALL nunca manter `Transaction` de um `Import` `failed`.
6. The system SHALL permitir só as transições `pending → processing`, `processing → completed` e `processing → failed`.

**Independent Test**: enviar a fatura XP numa conta "Cartão Nubank" e ver `failed` com zero transações.

---

### P1: Convenção de valor e mês de referência ⭐ MVP

**User Story**: Como usuário, quero que valor e mês signifiquem a mesma coisa em qualquer fonte, para somar tudo num relatório só.

**Why P1**: é a convenção que exige reimportar tudo se mudar (AD-001, AD-002).

**Acceptance Criteria**:

1. WHEN uma linha do CSV Nubank tem `Valor` em reais com ponto decimal THEN o sistema SHALL gravar `amount_cents` como o valor em centavos com o mesmo sinal (`-65.00` → `-6500`, `1200.50` → `120050`).
2. WHEN uma linha de fatura é compra ou IOF THEN o sistema SHALL gravar `amount_cents` negativo.
3. WHEN uma linha de fatura é estorno, crédito ou pagamento THEN o sistema SHALL gravar `amount_cents` positivo.
4. WHEN a linha vem da conta corrente ou é compra à vista no cartão THEN o sistema SHALL gravar `reference_month` como o dia 1 do mês de `occurred_on`.
5. WHEN a descrição da linha de fatura contém `Parcela <n>/<m>` THEN o sistema SHALL gravar `reference_month` como o dia 1 do mês de `statement_due_on`.
6. The system SHALL gravar em `occurred_on` a data impressa na linha, inclusive a data da compra original em parcelas.
7. WHEN uma linha do PDF Nubank tem data sem ano THEN o sistema SHALL usar o ano do vencimento, e SHALL usar o ano anterior se a data resultante for posterior ao vencimento.
8. WHEN o importador de cartão lê o PDF THEN o sistema SHALL gravar `statement_due_on` no `Import` com a data de vencimento impressa na fatura.
9. The system SHALL gravar `description` exatamente como veio no arquivo.

**Independent Test**: importar a fatura XP anonimizada com uma parcela de compra de 2025 e ver a parcela no mês do vencimento, com a data original preservada.

---

### P1: Nada contado duas vezes ⭐ MVP

**User Story**: Como usuário, quero reenviar extratos sobrepostos sem duplicar gastos.

**Why P1**: extratos de conta se sobrepõem por natureza; duplicar invalida o relatório (AD-003).

**Acceptance Criteria**:

1. WHEN uma linha do CSV tem `Identificador` já existente como `external_id` na mesma `Account` THEN o sistema SHALL ignorar a linha e contá-la em `skipped_count`.
2. WHEN um `Import` de CSV termina THEN o sistema SHALL mostrar "<imported_count> importadas, <skipped_count> já existentes".
3. WHEN o mesmo `Identificador` existe só em outra `Account` THEN o sistema SHALL importar a linha normalmente.
4. IF já existe um `Import` `completed` na mesma `Account` com o mesmo `statement_due_on` THEN o sistema SHALL marcar o novo `Import` `failed` com "Fatura com vencimento em dd/mm/aaaa já importada" e zero transações.
5. WHEN o `Import` anterior da mesma fatura está `failed` ou foi apagado THEN o sistema SHALL aceitar a nova importação.
6. WHEN uma fatura tem duas linhas idênticas (data, descrição e valor) THEN o sistema SHALL gravar as duas.
7. IF dois `Import` da mesma fatura são processados ao mesmo tempo THEN o sistema SHALL terminar no máximo um como `completed` e o outro `failed` com a mensagem de fatura já importada.

**Independent Test**: importar o mesmo CSV duas vezes e ver "0 importadas, N já existentes" na segunda.

---

### P1: Categorizar por regra na importação ⭐ MVP

**User Story**: Como usuário, quero que as transações já entrem categorizadas pelas minhas regras.

**Why P1**: sem isso a meta de menos de 20 "Sem categoria" por mês não se cumpre.

**Acceptance Criteria**:

1. WHEN a descrição de uma transação importada contém o `pattern` de uma `CategoryRule` do usuário (sem diferenciar maiúsculas) THEN o sistema SHALL gravar a categoria da regra e `category_source` `rule`.
2. WHEN mais de uma regra casa THEN o sistema SHALL usar a regra de `pattern` mais longo, e em empate de tamanho a regra criada primeiro.
3. WHEN nenhuma regra casa THEN o sistema SHALL gravar `category_id` e `category_source` nulos.
4. The system SHALL aplicar as regras na mesma transação de banco que grava as linhas do `Import`.

**Independent Test**: importar o CSV com uma linha "Pagamento de fatura" e vê-la em Transferência com origem `rule`.

---

### P2: Conferência do total da fatura

**User Story**: Como usuário, quero saber quando o importador leu menos compras do que a fatura cobra.

**Why P2**: pega bug de parser cedo, mas o `Import` funciona sem ela.

**Acceptance Criteria**:

1. WHERE o layout da fatura imprime o total de compras, WHEN o `Import` termina THEN o sistema SHALL comparar esse total à soma das compras interpretadas.
2. IF a soma diverge do total impresso THEN o sistema SHALL marcar o `Import` `completed`, gravar a diferença em `total_mismatch_cents` e mostrar "Diferença de R$ X entre o total da fatura e as linhas importadas".
3. WHEN a soma é igual ao total impresso THEN o sistema SHALL gravar `total_mismatch_cents` nulo e não mostrar aviso.

**Independent Test**: importar a fatura Nubank anonimizada com uma linha removida do fixture e ver o aviso de diferença.

---

### P1: Listar e desfazer importações ⭐ MVP

**User Story**: Como usuário, quero ver o que importei e apagar um arquivo enviado errado.

**Why P1**: é o caminho de correção de todo erro de importação (AD-003).

**Acceptance Criteria**:

1. The system SHALL listar em `/imports` só os `Import` das contas do usuário da sessão, do mais recente ao mais antigo, com conta, data de envio, status e contagens.
2. WHEN o usuário apaga um `Import` `completed` ou `failed` THEN o sistema SHALL apagar o `Import`, o arquivo anexado e as transações dele, e redirecionar (303) para `/imports`.
3. IF o usuário tenta apagar um `Import` `pending` ou `processing` THEN o sistema SHALL redirecionar (303) para `/imports/:id` com "Aguarde o processamento terminar" e SHALL não apagar nada.
4. IF `:id` pertence a outro usuário em `show` ou `destroy` THEN o sistema SHALL responder 404.

**Independent Test**: apagar um `Import` concluído e ver as transações dele saírem de `/transactions`.

---

## Edge Cases

- IF o CSV tem só o cabeçalho THEN o sistema SHALL marcar o `Import` `completed` com "0 importadas, 0 já existentes".
- IF o cabeçalho do CSV não é `Data,Valor,Identificador,Descrição` THEN o sistema SHALL tratar como arquivo não reconhecido (Tudo ou nada AC 2).
- IF o PDF da fatura não tem data de vencimento legível THEN o sistema SHALL tratar como arquivo não reconhecido.
- WHEN a mesma linha tem `Identificador` repetido dentro do mesmo CSV THEN o sistema SHALL gravar a primeira e contar as demais em `skipped_count`.

## Implicit-Requirement Sweep

- Input validation & bounds: Enviar AC 3-5 (tipo, 5 MB, ausente).
- Failure / partial-failure: Tudo ou nada AC 2-5.
- Idempotency / duplicates: Nada contado duas vezes AC 1-7; edge case de `Identificador` repetido.
- Auth boundaries: Enviar AC 6; Listar AC 1, 4 (AD-005). Rate limit N/A because um usuário por conjunto de dados e upload já limitado a 5 MB.
- Concurrency / ordering: Nada contado duas vezes AC 7 + índices únicos (Assumptions); Listar AC 3 (não apagar em processamento).
- Data lifecycle: Listar AC 2 (apagar `Import` apaga transações e arquivo); apagar `Account` em cascata (accounts).
- Observability: Tudo ou nada AC 4 (log com id e classe do erro).
- External-dependency failure: `pdftotext` ausente cai em Tudo ou nada AC 4.
- State-transition integrity: Tudo ou nada AC 6; Enviar AC 7.

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| IMP-01 | P1: Enviar - AC 1 | T14 | Verified |
| IMP-02 | P1: Enviar - AC 2 | T14 | Verified |
| IMP-03 | P1: Enviar - AC 3 | T1, T14 | Verified |
| IMP-04 | P1: Enviar - AC 4 | T1, T14 | Verified |
| IMP-05 | P1: Enviar - AC 5 | T1, T14 | Verified |
| IMP-06 | P1: Enviar - AC 6 | T14 | Verified |
| IMP-07 | P1: Enviar - AC 7 | T11, T13 | Verified |
| IMP-08 | P1: Enviar - AC 8 | T13, T15 | Verified |
| IMP-09 | P1: Tudo ou nada - AC 1 | T11 | Verified |
| IMP-10 | P1: Tudo ou nada - AC 2 | T7, T11 | Verified |
| IMP-11 | P1: Tudo ou nada - AC 3 | T11 | Verified |
| IMP-12 | P1: Tudo ou nada - AC 4 | T11 | Verified |
| IMP-13 | P1: Tudo ou nada - AC 5 | T2, T11 | Verified |
| IMP-14 | P1: Tudo ou nada - AC 6 | T1 | Verified |
| IMP-15 | P1: Valor e mês - AC 1 | T4, T6 | Verified |
| IMP-16 | P1: Valor e mês - AC 2 | T8, T9 | Verified |
| IMP-17 | P1: Valor e mês - AC 3 | T8, T9 | Verified |
| IMP-18 | P1: Valor e mês - AC 4 | T4, T6 | Verified |
| IMP-19 | P1: Valor e mês - AC 5 | T4, T9 | Verified |
| IMP-20 | P1: Valor e mês - AC 6 | T6, T9 | Verified |
| IMP-21 | P1: Valor e mês - AC 7 | T8 | Verified |
| IMP-22 | P1: Valor e mês - AC 8 | T8, T9 | Verified |
| IMP-23 | P1: Valor e mês - AC 9 | T6, T8, T9 | Verified |
| IMP-24 | P1: Nada duas vezes - AC 1 | T11 | Verified |
| IMP-25 | P1: Nada duas vezes - AC 2 | T15 | Verified |
| IMP-26 | P1: Nada duas vezes - AC 3 | T11 | Verified |
| IMP-27 | P1: Nada duas vezes - AC 4 | T12 | Verified |
| IMP-28 | P1: Nada duas vezes - AC 5 | T12 | Verified |
| IMP-29 | P1: Nada duas vezes - AC 6 | T11 | Verified |
| IMP-30 | P1: Nada duas vezes - AC 7 | T12 | Verified |
| IMP-31 | P1: Regra na importação - AC 1 | T10, T11 | Verified |
| IMP-32 | P1: Regra na importação - AC 2 | T10 | Verified |
| IMP-33 | P1: Regra na importação - AC 3 | T10, T11 | Verified |
| IMP-34 | P1: Regra na importação - AC 4 | T11 | Verified |
| IMP-35 | P2: Conferência do total - AC 1 | T8, T9 | Verified |
| IMP-36 | P2: Conferência do total - AC 2 | T11, T15 | Verified |
| IMP-37 | P2: Conferência do total - AC 3 | T11, T15 | Verified |
| IMP-38 | P1: Listar e desfazer - AC 1 | T16 | Verified |
| IMP-39 | P1: Listar e desfazer - AC 2 | T16 | Verified |
| IMP-40 | P1: Listar e desfazer - AC 3 | T16 | Verified |
| IMP-41 | P1: Listar e desfazer - AC 4 | T15, T16 | Verified |
| IMP-42 | Edge Cases - CSV só com cabeçalho | T6, T11 | Verified |
| IMP-43 | Edge Cases - cabeçalho CSV diferente | T6 | Verified |
| IMP-44 | Edge Cases - PDF sem vencimento | T8, T9 | Verified |
| IMP-45 | Edge Cases - Identificador repetido no mesmo CSV | T11 | Verified |

**Coverage:** 45 total, 45 mapped to tasks, 0 unmapped

---

## Success Criteria

- [ ] As 3 amostras anonimizadas importam como `completed` com contagens conferidas à mão.
- [ ] Reimportar qualquer amostra não cria nenhuma transação nova.
- [ ] Nenhum `Import` `failed` tem transação.
