# Reports Specification

Fonte: `.design/controle-de-gastos.md` › Report + Key decision 5. Slice 6 de 6. Depende de: categories, imports, categorization.

## Problem Statement

Daniel quer responder "quanto gastei na categoria X no mês Y" só pelo app. O relatório soma por `reference_month` (AD-002) só categorias `expense`, mantém "Sem categoria" no total e tira transferências e receitas, para que o pagamento de fatura não conte o gasto duas vezes.

## Goals

- [ ] Depois de 3 meses de uso, qualquer "categoria X no mês Y" responde-se em `/reports/aaaa-mm` sem abrir extrato ou fatura (revisão em 2027-01-31).
- [ ] O total do mês nunca omite transação de categoria `expense` nem sem categoria.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Gráfico | default do design: tabelas; gráfico de barras só depois da entrega, se sobrar prazo |
| Orçamento ou limite por categoria | não é a pergunta de Daniel |
| Relatório de receitas, transferências, saldo ou investimentos | Key decision 5; fora do problema |
| Exportar (CSV, PDF) | não pedido |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Visualização | tabelas no mês e no histórico, sem gráfico | default do design (open item 1) | n |
| Mês inicial de `GET /` | mês corrente; se não tiver transação, o mês mais recente com transação, mesmo que seja posterior ao corrente; se o usuário não tiver nenhuma, o mês corrente (estado vazio) | default do design (open item 2); mês futuro confirmado por Daniel em 2026-09-26 | y |
| Como o gasto é exibido | gasto = −(soma de `amount_cents`) por categoria, então saída aparece positiva e estorno abate; saldo negativo (mais estorno que compra) aparece como `-R$ 12,00` | AD-001 guarda saída negativa; leitor espera gasto positivo | n |
| Soma de "Sem categoria" | considera o sinal de todas as transações sem categoria (entrada sem categoria abate) | Key decision 5 manda contar tudo que está sem categoria; o aviso empurra a categorizar | n |
| Categoria `expense` sem transação no mês, ou com gasto líquido zero | não aparece na tabela do mês; no histórico, a linha some quando o gasto líquido é zero em todos os meses da janela. Vale também para "Sem categoria", mas o aviso continua contando as transações | tabela curta; zero não responde a pergunta; confirmado por Daniel em 2026-09-26 | y |
| Ordem das linhas no mês | gasto decrescente, empate por nome; "Sem categoria" sempre por último. Ordem por nome, aqui e no histórico, é a de `order(:name)` no PostgreSQL (collation do banco, igual a `/categories`) | o maior gasto primeiro responde "onde gasto" | n |
| "Mês com dado" no histórico | mês com ao menos uma transação do usuário, de qualquer categoria | o design não define; qualquer importação marca o mês | n |
| Ordem no histórico | meses em ordem cronológica nas colunas; categorias por nome nas linhas, "Sem categoria" por último | leitura da esquerda para a direita | n |
| Navegação entre meses | cabeçalho de mês no histórico linka para `/reports/aaaa-mm` | usa a tabela existente, sem controle novo | n |
| `month` inválido na rota | 404 | rota com formato fixo `aaaa-mm` | n |
| `GET /` | passa a ser a rota de relatório (substitui o `root` provisório da slice authentication) | design: `GET /` redireciona para o mês corrente | y |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Gasto por categoria no mês ⭐ MVP

**User Story**: Como usuário, quero ver quanto gastei por categoria num mês para saber para onde vai o dinheiro.

**Why P1**: é a pergunta que o app existe para responder.

**Acceptance Criteria**:

1. WHEN o usuário abre `GET /` THEN o sistema SHALL redirecionar (302) para `/reports/<mês inicial>` segundo a regra de mês inicial.
2. WHEN o usuário abre `/reports/aaaa-mm` THEN o sistema SHALL mostrar uma linha por categoria `expense` com transações naquele `reference_month`, com o gasto = −(soma de `amount_cents`) formatado `R$ 1.234,56`.
3. The system SHALL excluir do relatório as transações de categorias `transfer` e `income`.
4. WHEN o mês tem transações sem categoria THEN o sistema SHALL mostrar a linha "Sem categoria" com o gasto delas e SHALL incluí-lo no total.
5. WHEN o mês tem transações sem categoria THEN o sistema SHALL mostrar o aviso "1 transação sem categoria" (uma) ou "<N> transações sem categoria" (mais de uma) com link para `/transactions?uncategorized=1&month=aaaa-mm`.
6. WHEN uma categoria `expense` tem compra de R$ 100,00 e estorno de R$ 30,00 no mês THEN o sistema SHALL mostrar R$ 70,00 nela.
7. The system SHALL mostrar o total do mês como a soma das linhas exibidas.
8. WHILE o mês não tem nenhuma transação do usuário, WHEN ele abre `/reports/aaaa-mm` THEN o sistema SHALL mostrar o estado vazio com link para `/imports/new`.
9. WHEN o usuário clica numa categoria THEN o sistema SHALL abrir `/transactions?month=aaaa-mm&category_id=<id>`.
10. IF o segmento de mês não está no formato `aaaa-mm` ou tem mês fora de 01-12 THEN o sistema SHALL responder 404.
11. The system SHALL somar só transações das contas do usuário da sessão.
12. WHEN o usuário clica na linha "Sem categoria" THEN o sistema SHALL abrir `/transactions?uncategorized=1&month=aaaa-mm`.

**Independent Test**: importar a fatura anonimizada, categorizar uma compra em Mercado e ver Mercado com o valor em `/reports/aaaa-mm`, sem a linha de pagamento de fatura.

---

### P1: Histórico mês × categoria ⭐ MVP

**User Story**: Como usuário, quero comparar categorias mês a mês para ver tendência.

**Why P1**: a meta de sucesso é responder para qualquer mês, não só o corrente.

**Acceptance Criteria**:

1. WHEN o usuário abre `/reports` THEN o sistema SHALL mostrar uma tabela com os últimos 12 meses com dado nas colunas, em ordem cronológica.
2. The system SHALL mostrar nas linhas do histórico as categorias `expense` com gasto em algum desses meses, mais "Sem categoria" quando houver, com o gasto de cada célula calculado como no relatório do mês.
3. The system SHALL mostrar uma linha de total por mês igual ao total de `/reports/aaaa-mm` daquele mês.
4. WHEN o usuário clica numa célula THEN o sistema SHALL abrir `/transactions?month=aaaa-mm&category_id=<id>` (ou `uncategorized=1&month=aaaa-mm` para "Sem categoria").
5. WHEN o usuário clica no cabeçalho de um mês THEN o sistema SHALL abrir `/reports/aaaa-mm`.
6. WHILE o usuário não tem nenhuma transação, WHEN ele abre `/reports` THEN o sistema SHALL mostrar o estado vazio com link para `/imports/new`.
7. The system SHALL mostrar no `nav` o link "Relatórios" para `/reports`, marcado com `aria-current="page"` em `/reports` e em `/reports/aaaa-mm`.

**Independent Test**: com transações em 3 meses, abrir `/reports` e conferir que o total de cada coluna bate com o relatório do mês.

---

### P1: Jornada ponta a ponta ⭐ MVP

**User Story**: Como avaliador do curso, quero ver a jornada principal rodando num navegador de verdade.

**Why P1**: restrição do curso (Playwright no caminho feliz).

**Acceptance Criteria**:

1. WHEN um visitante se cadastra, cria a conta "Cartão XP", importa a fatura XP anonimizada, categoriza uma transação sem categoria e abre o relatório do mês de vencimento THEN o sistema SHALL mostrar a categoria escolhida com o valor daquela transação no relatório.

**Independent Test**: `docker compose run --rm web bundle exec rspec spec/system` verde com o fixture anonimizado (AD-011). A transação categorizada é a parcela "CURSO EXEMPLO - Parcela 2/5", porque só parcela cai no mês de vencimento (AD-002); compra à vista cai no mês de `occurred_on`.

---

## Edge Cases

- WHEN a única transação de uma categoria `expense` no mês é um estorno THEN o sistema SHALL mostrá-la com gasto negativo (`-R$ 30,00`) e abater do total.
- WHEN o usuário tem menos de 12 meses com dado THEN o sistema SHALL mostrar só os meses existentes no histórico.
- WHEN uma categoria muda de `expense` para `transfer` THEN o sistema SHALL deixar de mostrá-la em todos os meses na próxima leitura.
- WHILE o mês corrente não tem transação, WHEN o mês mais recente com transação é posterior ao corrente THEN `GET /` SHALL redirecionar (302) para esse mês.
- WHEN o gasto líquido de uma categoria (ou de "Sem categoria") é zero no mês THEN o sistema SHALL omitir a linha em `/reports/aaaa-mm`; WHEN é zero em todos os meses do histórico THEN o sistema SHALL omitir a linha em `/reports`.

## Implicit-Requirement Sweep

- Input validation: Mês AC 10.
- Auth boundaries: Mês AC 11 (AD-005); `/transactions` já aplica 404 (categorization).
- Remaining dimensions (falha parcial, idempotência, concorrência, ciclo de vida, dependência externa, transições de estado, observabilidade) N/A for this scope - leitura pura sobre dados já gravados.

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| REP-01 | P1: Mês - AC 1 | T2, T5 | Verified |
| REP-02 | P1: Mês - AC 2 | T2, T4 | Verified |
| REP-03 | P1: Mês - AC 3 | T1, T4 | Verified |
| REP-04 | P1: Mês - AC 4 | T1, T2, T4 | Verified |
| REP-05 | P1: Mês - AC 5 | T4 | Verified |
| REP-06 | P1: Mês - AC 6 | T2, T4 | Verified |
| REP-07 | P1: Mês - AC 7 | T2, T4 | Verified |
| REP-08 | P1: Mês - AC 8 | T2, T4 | Verified |
| REP-09 | P1: Mês - AC 9 | T4 | Verified |
| REP-10 | P1: Mês - AC 10 | T4 | Verified |
| REP-11 | P1: Mês - AC 11 | T2, T4 | Verified |
| REP-12 | P1: Histórico - AC 1 | T3, T6 | Verified |
| REP-13 | P1: Histórico - AC 2 | T3, T6 | Verified |
| REP-14 | P1: Histórico - AC 3 | T3, T6 | Verified |
| REP-15 | P1: Histórico - AC 4 | T6 | Verified |
| REP-16 | P1: Histórico - AC 5 | T6 | Verified |
| REP-17 | P1: Histórico - AC 6 | T6 | Verified |
| REP-18 | P1: Jornada ponta a ponta - AC 1 | T7 | Verified |
| REP-19 | Edge Cases - só estorno na categoria | T2, T4 | Verified |
| REP-20 | Edge Cases - menos de 12 meses | T3, T6 | Verified |
| REP-21 | Edge Cases - categoria muda de kind | T1, T2, T3 | Verified |
| REP-22 | P1: Mês - AC 12 | T4 | Verified |
| REP-23 | P1: Histórico - AC 7 | T6 | Verified |
| REP-24 | Edge Cases - mês inicial futuro | T5 | Verified |
| REP-25 | Edge Cases - gasto líquido zero | T2, T3, T4, T6 | Verified |

**Coverage:** 25 total, 25 mapped to tasks, 0 unmapped

---

## Success Criteria

- [ ] "Quanto gastei em X no mês Y" respondido pelo app para os 3 meses de uso (revisão 2027-01-31, Daniel).
- [ ] Total do histórico bate com o relatório do mês em todos os meses (request spec prova).
