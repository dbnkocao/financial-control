# Categorization Specification

Fonte: `.design/controle-de-gastos.md` › Categorization + Key decision 6. Slice 5 de 6. Depende de: categories, imports.

## Problem Statement

O que nenhuma regra casou chega como "Sem categoria". Sem uma fila rápida para categorizar, a meta de responder "quanto gastei em X" não se cumpre. Cada escolha manual pode virar uma `CategoryRule`, inclusive para Pix recorrente, para que o mês seguinte chegue mais categorizado.

## Goals

- [ ] A partir do 2º mês, menos de 20 transações por mês ficam em "Sem categoria" (métrica do design).
- [ ] Categorizar uma transação é um clique e não recarrega a página.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Regra por expressão regular | nas amostras trechos bastam |
| Categorização por IA | fora do curso e do prazo |
| Categorização em lote (várias de uma vez) | não pedido; a regra cobre o caso repetitivo |
| Reaplicar regras a transações já categorizadas | regra nunca sobrescreve (Key decision 6) |
| Dividir uma transação entre categorias | não pedido |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Trecho sugerido na oferta de regra | campo de texto pré-preenchido com a descrição inteira da transação, editável antes de enviar | usuário recorta o trecho útil (ex.: nome do destinatário do Pix); o design não define o trecho | n |
| Unicidade e forma do `pattern` | gravado como digitado, sem `strip` (o padrão "Pagamento em " depende do espaço final); único por usuário sem diferenciar maiúsculas | o casamento já ignora maiúsculas; "UBER" e "uber" seriam a mesma regra | n |
| Empate de tamanho entre padrões que casam | vence a regra criada primeiro (menor `id`) | resultado determinístico | n |
| Editar uma regra | grava o novo `pattern`/categoria, não reaplica a nada | design só aplica na criação e na importação | n |
| Voltar uma transação para "Sem categoria" | não suportado; só troca de categoria | design não pede; YAGNI | n |
| Paginação de `/transactions` | sem paginação | ~100 transações/mês; filtro por mês limita a lista | n |
| `/transactions` sem parâmetros | lista todas as transações do usuário | filtros são opcionais no design | n |
| Categorias oferecidas no seletor | todas as do usuário, de qualquer `kind` | pagamento e receita também precisam de categoria | n |
| Matcher de regra | o mesmo objeto usado pela importação (IMP-31/32) | uma só representação da regra de casamento | n |
| Status do redirect depois de apagar | 303 `see_other`, não 302 | redirect depois de `DELETE` precisa de 303 para o navegador/Turbo seguir com `GET`; mesmo critério de AUTH-08, ACCT-10, CAT-10 e IMP-39; corrigido no Execute do T7 | n |
| Categorizar sem Turbo (HTML) | redireciona com 303 para a fila (`uncategorized=1`) ou para a lista completa | fallback do formulário quando Turbo não está ativo; definido no T5, testado na rodada de correção do Verifier | n |
| Link "relatório" antes da slice reports | aponta para `/`, que vira o relatório na slice reports | a URL fica estável entre as slices | n |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Fila "Sem categoria" ⭐ MVP

**User Story**: Como usuário, quero ver só o que falta categorizar e resolver uma transação por vez sem recarregar a página.

**Why P1**: sem isso "Sem categoria" cresce e o relatório não responde a pergunta.

**Acceptance Criteria**:

1. WHEN o usuário abre `/transactions?uncategorized=1` THEN o sistema SHALL listar só as transações dele com `category_id` nulo, por `occurred_on` decrescente, com data `dd/mm/aaaa`, descrição, conta e valor `R$ 1.234,56` (negativo como `-R$ 65,00`).
2. WHILE o usuário não tem transação sem categoria, WHEN ele abre `/transactions?uncategorized=1` THEN o sistema SHALL mostrar "Tudo categorizado" com link para o relatório (`/`).
3. WHEN `month=aaaa-mm` é informado THEN o sistema SHALL listar só as transações com `reference_month` naquele mês.
4. WHEN `category_id` é informado THEN o sistema SHALL listar só as transações daquela categoria.
5. WHEN o usuário envia `PATCH /transactions/:id` com `category_id` próprio THEN o sistema SHALL gravar a categoria com `category_source` `manual`.
6. WHEN a categorização de AC 5 ocorre na fila `uncategorized=1` THEN o sistema SHALL responder com Turbo Stream que remove a linha da fila e mostra a oferta "Criar regra para '<trecho>'?".
7. WHEN o usuário recategoriza uma transação já categorizada (por regra ou manual) THEN o sistema SHALL sobrescrever a categoria, gravar `category_source` `manual` e atualizar a linha via Turbo Stream.
8. IF `:id` da transação ou `category_id` pertence a outro usuário THEN o sistema SHALL responder 404 e SHALL não alterar nada.
9. IF `month` não está no formato `aaaa-mm` THEN o sistema SHALL ignorar o filtro de mês.

**Independent Test**: com uma transação sem categoria, escolher "Mercado" e ver a linha sumir e a oferta de regra aparecer.

---

### P1: Criar regra a partir da transação ⭐ MVP

**User Story**: Como usuário, quero transformar uma categorização em regra, inclusive para Pix recorrente, para não repetir a escolha todo mês.

**Why P1**: é o mecanismo que derruba "Sem categoria" a partir do 2º mês.

**Acceptance Criteria**:

1. WHEN o usuário envia `POST /category_rules` com `pattern` não vazio e `category_id` próprio THEN o sistema SHALL gravar a `CategoryRule`.
2. WHEN uma `CategoryRule` é criada THEN o sistema SHALL aplicá-la às transações do usuário com `category_id` nulo cuja descrição contém o `pattern` (sem diferenciar maiúsculas), gravando `category_source` `rule`.
3. WHEN a regra é criada via Turbo Stream THEN o sistema SHALL mostrar "Regra criada, N transações categorizadas", com N igual ao número de transações de AC 2.
4. The system SHALL nunca alterar, ao aplicar regras, uma transação que já tem categoria.
5. WHEN o `pattern` é o nome do destinatário de um Pix (ex.: "FULANO DE TAL") THEN o sistema SHALL categorizar as transações "Transferência enviada pelo Pix - FULANO DE TAL - ..." sem categoria, igual a qualquer regra.
6. IF o `pattern` já existe em outra regra do usuário (sem diferenciar maiúsculas) THEN o sistema SHALL responder 422 com "Padrão já está em uso" no campo padrão e SHALL não gravar.
7. IF `pattern` está vazio THEN o sistema SHALL responder 422 com "Padrão não pode ficar em branco" no campo padrão e SHALL não gravar.
8. IF `category_id` pertence a outro usuário THEN o sistema SHALL responder 404 e SHALL não gravar.

**Independent Test**: categorizar um Pix, aceitar a oferta com o nome do destinatário e ver as outras transações daquele Pix saírem da fila.

---

### P2: Gerenciar regras

**User Story**: Como usuário, quero ver, corrigir e apagar minhas regras.

**Why P2**: a criação pela fila cobre o uso diário; a lista é manutenção.

**Acceptance Criteria**:

1. The system SHALL listar em `/category_rules` só as regras do usuário, ordenadas por `pattern`, com o nome da categoria.
2. WHEN o usuário envia `PATCH /category_rules/:id` com `pattern` e `category_id` válidos THEN o sistema SHALL gravar e redirecionar (302) para `/category_rules`, sem alterar transação nenhuma.
3. WHEN o usuário apaga uma regra THEN o sistema SHALL manter a categoria das transações categorizadas por ela e redirecionar (303) para `/category_rules`.
4. IF `:id` pertence a outro usuário em `edit`, `update` ou `destroy` THEN o sistema SHALL responder 404.
5. IF `category_id` de `PATCH /category_rules/:id` pertence a outro usuário THEN o sistema SHALL responder 404 e SHALL não alterar a regra.

**Independent Test**: apagar a regra "Pagamento de fatura" e ver as transações dela continuarem em Transferência.

---

## Edge Cases

- WHEN duas regras casam com a mesma transação na criação de AC 2 THEN o sistema SHALL aplicar a de `pattern` mais longo entre todas as regras do usuário (mesmo matcher da importação).
- WHEN o `pattern` tem espaços nas pontas THEN o sistema SHALL gravá-lo e casá-lo com os espaços.

## Implicit-Requirement Sweep

- Input validation: Regra AC 6-7; Fila AC 9.
- Auth boundaries: Fila AC 8; Regra AC 8; Gerenciar AC 1, 4, 5 (AD-005).
- Idempotency / duplicates: Regra AC 6; Regra AC 4 (reaplicar não muda o categorizado).
- State-transition integrity: `category_source` só vai de nulo → `rule`/`manual` e de `rule` → `manual` (Fila AC 5, 7; Regra AC 2, 4).
- Remaining dimensions (concorrência, dependência externa, observabilidade, ciclo de vida) N/A for this scope - operações síncronas de um usuário sobre dados já importados.

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| CATZ-01 | P1: Fila - AC 1 | T2, T4 | Implementing |
| CATZ-02 | P1: Fila - AC 2 | T4 | Implementing |
| CATZ-03 | P1: Fila - AC 3 | T2, T4 | Implementing |
| CATZ-04 | P1: Fila - AC 4 | T2, T4 | Implementing |
| CATZ-05 | P1: Fila - AC 5 | T2, T5 | Implementing |
| CATZ-06 | P1: Fila - AC 6 | T5 | Implementing |
| CATZ-07 | P1: Fila - AC 7 | T2, T5 | Implementing |
| CATZ-08 | P1: Fila - AC 8 | T5 | Implementing |
| CATZ-09 | P1: Fila - AC 9 | T2, T4 | Implementing |
| CATZ-10 | P1: Criar regra - AC 1 | T3, T6 | Implementing |
| CATZ-11 | P1: Criar regra - AC 2 | T3 | Implementing |
| CATZ-12 | P1: Criar regra - AC 3 | T6 | Implementing |
| CATZ-13 | P1: Criar regra - AC 4 | T3 | Implementing |
| CATZ-14 | P1: Criar regra - AC 5 | T3 | Implementing |
| CATZ-15 | P1: Criar regra - AC 6 | T1, T6 | Implementing |
| CATZ-16 | P1: Criar regra - AC 7 | T1, T6 | Implementing |
| CATZ-17 | P1: Criar regra - AC 8 | T6 | Implementing |
| CATZ-18 | P2: Gerenciar regras - AC 1 | T7 | Implementing |
| CATZ-19 | P2: Gerenciar regras - AC 2 | T7 | Implementing |
| CATZ-20 | P2: Gerenciar regras - AC 3 | T7 | Implementing |
| CATZ-21 | P2: Gerenciar regras - AC 4 | T7 | Implementing |
| CATZ-22 | Edge Cases - padrão mais longo na criação | T3 | Implementing |
| CATZ-23 | Edge Cases - padrão com espaços nas pontas | T1, T3 | Implementing |
| CATZ-24 | P2: Gerenciar regras - AC 5 | T7 | Implementing |

**Coverage:** 23 total, 23 mapped to tasks, 0 unmapped

---

## Success Criteria

- [ ] Primeiro mês real categorizado em menos de 30 minutos somando importação.
- [ ] Nenhuma transação `manual` muda de categoria por regra (spec de modelo prova).
