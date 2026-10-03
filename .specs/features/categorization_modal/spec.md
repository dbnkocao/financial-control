# Categorization Modal Specification

Ajustes sobre slices entregues (subcategories, transaction_listing, categorization). Depende de: `/transactions`, `Transaction.filtered`, `CategoryRule`, `CategoryMatcher`.

## Problem Statement

Três atritos no fluxo de categorizar: (1) criar uma subcategoria escolhendo a categoria mãe não salva, porque o campo "Tipo" escondido continua obrigatório e o navegador bloqueia o envio sem mensagem; (2) a lista de transações tem dois botões ("Todas", "Sem categoria") soltos acima do filtro, quando "Sem categoria" cabe como opção do filtro de categoria; (3) categorizar uma transação só oferece criar regra depois, numa caixa à parte, e a regra aplica sempre, de forma síncrona, em todas as transações sem categoria que combinam.

## Goals

- [ ] Criar subcategoria com categoria mãe salva e herda o tipo da mãe.
- [ ] "Sem categoria" é uma opção do filtro de categoria; os dois botões somem.
- [ ] Categorizar uma transação abre um modal onde o usuário escolhe a categoria, se cria uma regra e se aplica a categoria às outras transações sem categoria com o mesmo padrão; a aplicação em massa roda em job.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Tela "Nova regra" em Regras | não pedido; regras nascem no modal e são editadas em Regras |
| Aplicar a transações já categorizadas | só as sem categoria, como a regra de hoje |
| Preview da contagem antes de aplicar | não pedido |
| Atualizar a lista em tempo real quando o job termina | o usuário recarrega; sem Turbo broadcast |
| Mudar o casamento de regras na importação | `CategoryMatcher` e `Imports::Process` ficam como estão |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Causa do bug da subcategoria | select `kind` escondido segue `required` e vazio; validação nativa bloqueia o envio | request specs do servidor passam; só o formulário "novo" falha | n |
| Correção | desabilitar os campos do grupo escondido; o servidor herda o `kind` da mãe | `kind` desabilitado não é enviado; `Category#inherit_kind_from_parent` já cobre | n |
| Valor do filtro "Sem categoria" | `category_id=none`; `uncategorized=1` continua aceito | links de Regras e do menu usam `uncategorized=1` | n |
| Filtro "Sem categoria" com outros filtros | combina com conta, descrição, datas e `per_page` | mesmo critério dos demais filtros | n |
| Dois checkboxes | "Criar regra" e "Aplicar às outras transações sem categoria com o mesmo padrão" são independentes | pedido do usuário: criar ou não, aplicar ou não | y |
| Job | só a aplicação em massa roda em job; criar a regra é um insert síncrono | pedido do usuário: o job faz a atribuição às outras | n |
| Padrão | campo de texto no modal, preenchido com a descrição da transação, editável, obrigatório se algum checkbox está marcado | mesmo padrão da oferta atual | n |
| Casamento do padrão | a descrição contém o padrão, sem diferenciar maiúsculas | mesma semântica de `CategoryRuleCreation` | n |
| Categoria aplicada pelo job | a categoria escolhida no modal, `category_source: rule` | a transação clicada fica `manual` | n |
| Regra duplicada | padrão já existente (sem diferenciar maiúsculas) responde 422, nada é salvo e o job não é enfileirado | unicidade já validada em `CategoryRule` | n |
| Onde o modal vale | lista inteira e fila "Sem categoria" | pedido: categorizar via modal | n |
| Oferta de regra atual e `POST /category_rules` | removidos; o modal os substitui | evita dois caminhos para criar regra | n |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Salvar subcategoria ⭐ MVP

**User Story**: Como usuário, quero criar uma subcategoria escolhendo a categoria mãe para organizar meus gastos.

**Why P1**: bug que impede o uso de subcategorias.

**Acceptance Criteria**:

1. WHEN o usuário escolhe uma categoria mãe no formulário de nova categoria THEN o sistema SHALL esconder e desabilitar o campo "Tipo".
2. WHEN o usuário envia o formulário com nome e categoria mãe THEN o sistema SHALL criar a subcategoria com o tipo da mãe.
3. WHEN o usuário volta a escolher a opção em branco da categoria mãe THEN o sistema SHALL mostrar e habilitar o campo "Tipo" de novo.

**Independent Test**: em "Nova categoria", digitar "Mercado", escolher "Alimentação" como mãe, salvar e ver a subcategoria na lista.

---

### P1: Filtrar por "Sem categoria" ⭐ MVP

**User Story**: Como usuário, quero escolher "Sem categoria" no filtro de categoria em vez de usar botões separados.

**Why P1**: pedido explícito.

**Acceptance Criteria**:

1. The system SHALL NOT mostrar os botões "Todas" e "Sem categoria" acima do formulário de filtros.
2. The system SHALL oferecer no select "Categoria" as opções, nesta ordem, "Todas", "Sem categoria" e as categorias.
3. WHEN `category_id=none` é informado THEN o sistema SHALL listar só as transações sem categoria, com o título "Sem categoria".
4. WHEN `uncategorized=1` é informado THEN o sistema SHALL listar só as sem categoria e marcar "Sem categoria" no select.
5. WHEN a lista tem mais de uma página com `category_id=none` THEN os links de paginação SHALL preservar `category_id=none`, `per_page` e os demais filtros.
6. WHEN o usuário segue "Limpar filtros" THEN o sistema SHALL abrir `/transactions` sem nenhum filtro.
7. IF `category_id=none` está ativo e nenhuma transação sem categoria satisfaz os filtros THEN o sistema SHALL mostrar "Nenhuma transação encontrada para os filtros" quando houver outro filtro preenchido e "Tudo categorizado" quando não houver.

**Independent Test**: com uma transação sem categoria e outra categorizada, escolher "Sem categoria" no filtro e ver só a primeira.

---

### P1: Categorizar por modal com regra e aplicação em massa ⭐ MVP

**User Story**: Como usuário, quero categorizar uma transação num modal e decidir se crio uma regra e se aplico a categoria às outras transações parecidas.

**Why P1**: pedido principal.

**Acceptance Criteria**:

1. The system SHALL mostrar em cada linha da lista um botão "Categorizar" no lugar do select inline com "Salvar".
2. WHEN o usuário clica em "Categorizar" THEN o sistema SHALL abrir um modal com o select "Categoria", o campo "Padrão" preenchido com a descrição da transação, o checkbox "Criar regra", o checkbox "Aplicar às outras transações sem categoria com o mesmo padrão" e o botão "Salvar".
3. WHEN o usuário envia o modal com uma categoria THEN o sistema SHALL categorizar a transação com `category_source: manual`.
4. WHEN "Criar regra" está marcado THEN o sistema SHALL criar uma `CategoryRule` do usuário com o padrão e a categoria escolhidos.
5. WHEN "Criar regra" está desmarcado THEN o sistema SHALL NOT criar regra.
6. WHEN "Aplicar às outras..." está marcado THEN o sistema SHALL enfileirar um job que categoriza, com a categoria escolhida e `category_source: rule`, as transações sem categoria do usuário cuja descrição contém o padrão sem diferenciar maiúsculas.
7. WHEN "Aplicar às outras..." está desmarcado THEN o sistema SHALL NOT enfileirar o job.
8. The system SHALL NOT alterar, no job, transações já categorizadas nem transações de outro usuário.
9. IF "Criar regra" está marcado e já existe regra do usuário com o mesmo padrão (sem diferenciar maiúsculas) THEN o sistema SHALL responder 422 à requisição Turbo com a mensagem "Padrão já está em uso", SHALL NOT categorizar a transação e SHALL NOT enfileirar o job; sem Turbo, SHALL redirecionar com 303 e a mensagem em `alert`.
10. IF "Criar regra" ou "Aplicar às outras..." está marcado e o padrão está em branco THEN o sistema SHALL responder 422 à requisição Turbo com a mensagem "Padrão não pode ficar em branco", SHALL NOT categorizar a transação e SHALL NOT enfileirar o job.
11. WHEN a lista é a fila "Sem categoria" e a categorização é salva THEN o sistema SHALL remover a linha da transação e fechar o modal.
12. WHEN a lista não é a fila e a categorização é salva THEN o sistema SHALL atualizar a linha com a nova categoria e fechar o modal.
13. WHEN "Aplicar às outras..." estava marcado e a categorização é salva THEN o sistema SHALL mostrar "Transação categorizada. As demais estão sendo atualizadas em segundo plano.".
14. IF a transação ou a categoria pertence a outro usuário THEN o sistema SHALL responder 404.
15. The system SHALL NOT oferecer mais a caixa "Criar regra para ...?" nem a rota `POST /category_rules`.

**Independent Test**: com três transações sem categoria "UBER TRIP", categorizar uma marcando os dois checkboxes e ver, após o job, as três com a categoria e uma regra "UBER TRIP" em Regras.

---

## Edge Cases

- WHEN o padrão tem `%` ou `_` THEN o job SHALL tratá-los como literais.
- WHEN a transação clicada também casa o padrão THEN o job SHALL deixá-la como está (já categorizada, `manual`).
- IF o usuário marca só "Criar regra" THEN o sistema SHALL criar a regra sem tocar nas outras transações.

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| SUBF-01 | P1: Salvar subcategoria (AC 1-3) | Tasks | Implementing |
| FILN-01 | P1: Sem categoria (AC 1, 2, 6) | Tasks | Implementing |
| FILN-02 | P1: Sem categoria (AC 3-5, 7) | Tasks | Implementing |
| MODL-01 | P1: Modal (AC 8 e edge cases do job) | Tasks | Implementing |
| MODL-02 | P1: Modal (AC 3-7, 9, 10, 14) | Tasks | Implementing |
| MODL-03 | P1: Modal (AC 1, 2, 11-13, 15) | Tasks | Implementing |

**Coverage:** 6 total, 6 mapped to tasks, 0 unmapped ✅

---

## Success Criteria

- [ ] Criar subcategoria com mãe funciona no navegador (system spec).
- [ ] Zero transações de outro usuário alteradas pelo job (spec com dois usuários).
- [ ] Nenhum caminho síncrono aplica regra em massa.
