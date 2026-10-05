# Report Filters and Charts Specification

Estende a slice `reports` a partir de `.design/relatorios-filtros-graficos.md` (Key decisions 1–5). Depende de: reports (`/reports`, `ReportHistory`), subcategories (AD-013), transaction_listing (precedente do filtro de categoria).

## Problem Statement

O histórico `/reports` mostra sempre os 12 meses mais recentes com dado e todas as categorias, só em números. Daniel não consegue isolar categorias, escolher o período nem ver de relance como uma categoria evolui ou para onde foi o dinheiro de um período de vários meses — hoje ele soma páginas mensais à mão. A banca (2026-10-23) é o prazo para demonstrar a análise.

## Goals

- [ ] Daniel responde "quanto gastei em X de jul a set" só em `/reports`, pela coluna Total ou pelo gráfico de composição.
- [ ] Daniel responde "X subiu ou caiu nos últimos 6 meses" só em `/reports`, pela linha da tabela ou pelo gráfico de evolução.
- [ ] Para o mesmo filtro, o total do período é o mesmo número na tabela e no gráfico.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Filtro por data exata (dia) | quebra a Key decision 2 de `controle-de-gastos.md`; relatório agrupa por mês de referência |
| Filtro por conta | não pedido |
| Exportar CSV/PDF | não pedido |
| Filtro ou gráfico em `/reports/:month` | `/reports` com período de 1 mês já responde; `/reports/:month` fica inalterado |
| Receita e transferência no relatório | Key decision 5 de `controle-de-gastos.md` |
| Gem de gráficos (Chartkick, groupdate) | uma página com dois gráficos; biblioteca JS vendorizada basta |
| Lembrar filtro na sessão | estado vive só na URL (design KD3) |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Base do período | intervalo fechado de meses de referência `from`..`to` (`aaaa-mm`) | discovery 2026-10-04 | y |
| Meses sem gasto no intervalo | aparecem como coluna (tabela) e zero (gráfico) | design KD1 | y |
| Período default | `to` = `MonthlyReport.initial_month_for(user)`; `from` = `to` − 11 meses | mantém 12 meses e o mesmo mês inicial da raiz | y |
| Só um limite informado | o limite ausente usa o seu default; depois aplica troca e corte | regra única, sem casos especiais | y |
| `from` depois de `to` | os dois trocam de lugar | design KD3 (diferente de `/transactions`, que não troca: aqui o período sempre tem colunas) | y |
| Intervalo maior que 24 meses | `from` vira `to` − 23 meses | design, default 1 da slice Report filter | y |
| Filtro de categorias | `category_ids[]` com ids de categorias `expense` do usuário e/ou `none`; mãe inclui subcategorias | discovery 2026-10-04 | y |
| Id de categoria não `expense`, de outro usuário, inexistente ou malformado | ignorado; se nenhum id válido sobra, vale "sem filtro" | design KD3: parâmetro inválido nunca vira 4xx | y |
| Seletor de categorias | botão "Categorias" abre painel com checkboxes mãe → subcategorias e "Sem categoria", reusando `disclosure_controller` | escolha de Daniel | y |
| Coluna Total por linha | sim, à direita, soma da linha no período | escolha de Daniel | y |
| Modo de visão | `view=table` (padrão) ou `view=chart`; outro valor vale `table` | discovery 2026-10-04 + design default 1 da slice Report chart | y |
| Modo gráfico mostra a tabela? | não; um modo por vez | escolha de Daniel ("alternar") | y |
| Gráfico de composição | barras horizontais, uma por categoria de topo (subcategorias somadas) e "Sem categoria", ordem decrescente de total | discovery + design | y |
| Empate no gráfico de composição | mantém a ordem por nome do banco de dados (mesma collation do `order(:name)` atual da tabela) | L-010; mesma regra já usada em `MonthlyReport` | y |
| Gráfico de evolução | barras verticais empilhadas, uma por mês, segmentos por categoria de topo na ordem do gráfico de composição | design | y |
| Tooltip com subcategorias | segmento ou barra de mãe com subcategoria com gasto lista a parte direta da mãe e cada subcategoria com valor diferente de zero | pedido de Daniel | y |
| Valor negativo (estorno líquido) | tabela mostra `-R$ 30,00` (helper `money` atual); gráfico desenha a barra para o lado negativo e o tooltip mostra `-R$ 30,00` | L-017 | y |
| Formato no gráfico | eixo e tooltip em `R$ 1.234,56`; mês no eixo como `mm/aaaa` | convenção do app | y |
| Biblioteca de gráfico | Chart.js vendorizada via `bin/importmap pin`, desenhada por um controller Stimulus | design default 2 da slice Report chart | y |
| Sem JavaScript | o modo gráfico mostra "Ative o JavaScript para ver o gráfico ou use o modo Tabela." dentro do elemento do gráfico | design: dados ficam acessíveis no modo tabela | y |
| "Limpar filtros" | volta a `/reports` mantendo só `view` | o modo é escolha de visão, não filtro | y |
| Links da alternância | levam o `from` e `to` efetivos (já normalizados) e os `category_ids[]` válidos | o link reproduz exatamente a tela vista | y |
| Mais de 8 categorias de topo no gráfico "Gasto por mês" | as 7 maiores do período mantêm série própria; as demais somam no segmento "Outras", cujo tooltip lista cada categoria agrupada com valor diferente de zero | paleta categórica tem 8 cores e não se repete (skill `dataviz`); escolha de Daniel em 2026-10-04 | y |
| Links de célula e cabeçalho de mês | inalterados (`/transactions?month=&category_id=` e `/reports/aaaa-mm`) | Boundary › Unchanged | y |

**Open questions:** none - all resolved or logged above.

### Implicit-requirement dimensions

| Dimension | Resolution |
| --------- | ---------- |
| Input validation & bounds | RPTF-04..09 (mês malformado, troca, corte em 24 meses, ids inválidos, `view` inválido) |
| Failure / partial-failure states | N/A because a operação só lê; não há gravação |
| Idempotency / retry / duplicate handling | N/A because `GET` puro, sem efeito colateral |
| Auth boundaries & rate limits | RPTF-08 (categoria de outro usuário ignorada) e somas só do usuário da sessão (RPTF-13); rota já exige sessão; rate limit N/A because uso individual |
| Concurrency / ordering | N/A because leitura; a ordem de exibição está em RPTF-11, RPTC-05 |
| Data lifecycle / expiry | N/A because nada é armazenado |
| Observability | N/A because página de leitura sem fluxo assíncrono; log padrão do Rails basta |
| External-dependency failure | RPTC-11 (JavaScript ou biblioteca indisponível: fallback e modo tabela) |
| State-transition integrity | RPTC-02..04 (modo tabela ↔ gráfico preserva filtro) |

---

## User Stories

### P1: Filtrar o histórico por período e categorias ⭐ MVP

**User Story**: Como usuário, quero escolher o período (meses) e as categorias do relatório para ver só o que me interessa e o total de cada categoria no período.

**Why P1**: sem filtro, o gráfico mostraria sempre o mesmo recorte; é a base das duas perguntas.

**Acceptance Criteria**:

1. WHEN o usuário abre `/reports` THEN o sistema SHALL mostrar um formulário `GET` com os campos de mês "De" e "Até", o botão "Categorias" que abre o painel de checkboxes, o botão "Filtrar" e o link "Limpar filtros".
2. WHEN `/reports` é aberto sem `from` nem `to` THEN o sistema SHALL mostrar como colunas os 12 meses consecutivos que terminam no mês de `MonthlyReport.initial_month_for` do usuário.
3. WHEN `from` e `to` válidos são informados THEN o sistema SHALL mostrar como colunas todos os meses de `from` a `to`, inclusive, em ordem cronológica, com célula vazia nos meses sem gasto da categoria.
4. IF `from` ou `to` não é um mês `aaaa-mm` válido THEN o sistema SHALL responder 200 usando o default daquele limite (AC 2).
5. IF só um dos limites é informado THEN o sistema SHALL usar o default (AC 2) para o limite ausente.
6. IF `from` é posterior a `to` THEN o sistema SHALL trocar os dois e mostrar o intervalo de `to` a `from`.
7. IF o intervalo tem mais de 24 meses THEN o sistema SHALL mostrar os 24 meses que terminam em `to` e preencher "De" com o mês ajustado.
8. IF um valor de `category_ids[]` não é `none` nem o id de uma categoria `expense` do usuário da sessão THEN o sistema SHALL ignorar aquele valor e responder 200.
9. IF nenhum valor de `category_ids[]` é válido THEN o sistema SHALL mostrar todas as categorias `expense` e "Sem categoria", como sem filtro.
10. WHEN `category_ids[]` contém o id de uma categoria mãe THEN o sistema SHALL somar a mãe e todas as subcategorias dela.
11. WHEN `category_ids[]` contém só o id de uma subcategoria THEN o sistema SHALL mostrar a linha dessa subcategoria e a mãe como linha sem valores (stub), sem somar o gasto direto da mãe.
12. WHEN `category_ids[]` contém `none` THEN o sistema SHALL incluir a linha "Sem categoria"; IF `category_ids[]` tem algum valor válido e não contém `none` THEN o sistema SHALL omitir a linha "Sem categoria" e o gasto dela dos totais.
13. The system SHALL somar só transações do usuário da sessão em categorias `expense` ou sem categoria, por mês de referência.
14. The system SHALL mostrar à direita de cada linha a coluna "Total" com a soma da linha no período, e na linha "Total" a soma do período inteiro.
15. The system SHALL mostrar valor negativo com sinal no formato `-R$ 30,00`, tanto nas células quanto na coluna "Total".
16. WHEN a lista é exibida com filtros THEN o sistema SHALL mostrar no formulário "De" e "Até" com o período efetivo e marcar os checkboxes das categorias válidas filtradas.
17. WHEN o usuário clica "Limpar filtros" THEN o sistema SHALL abrir `/reports` sem `from`, `to` nem `category_ids[]`, mantendo `view`.
18. IF o usuário não tem nenhuma transação THEN o sistema SHALL mostrar "Nenhuma transação importada" com o link "Importar arquivo".
19. IF o usuário tem transações mas o período e as categorias filtradas não têm gasto THEN o sistema SHALL mostrar "Nenhum gasto no período" com o link "Limpar filtros".
20. The system SHALL manter os links atuais: cabeçalho de mês para `/reports/aaaa-mm` e célula para `/transactions?month=&category_id=` (ou `uncategorized=1` em "Sem categoria").

**Independent Test**: com transações em jun–set em Mercado (com subcategoria Hortifruti) e Transporte, abrir `/reports?from=2026-07&to=2026-09&category_ids[]=<Mercado>` e ver 3 colunas de mês, linhas Mercado e Hortifruti, coluna Total e total do período só de Mercado + Hortifruti.

---

### P2: Ver o relatório em gráficos

**User Story**: Como usuário, quero alternar entre tabela e gráfico para ver a composição do período e a evolução mês a mês sem ler números.

**Why P2**: depende do filtro (P1); é o que a banca vai ver, mas a tabela filtrada já responde as perguntas.

**Acceptance Criteria**:

1. WHEN `/reports` é exibido com transações THEN o sistema SHALL mostrar os links "Tabela" e "Gráfico", marcando o modo atual com `aria-current="page"`.
2. WHEN `view` está ausente ou não é `chart` THEN o sistema SHALL mostrar o modo tabela.
3. WHEN o usuário clica "Gráfico" ou "Tabela" THEN o sistema SHALL abrir `/reports` com o mesmo `from`, `to` efetivos e `category_ids[]` válidos, mudando só `view`.
4. WHILE `view=chart` WHEN o usuário aplica o filtro THEN o sistema SHALL manter `view=chart`.
5. WHILE `view=chart` the system SHALL mostrar o gráfico "Gasto por categoria no período" com uma barra horizontal por categoria de topo (subcategorias somadas na mãe) e "Sem categoria", com o total do período, em ordem decrescente de total, empates na ordem por nome do banco.
6. WHILE `view=chart` the system SHALL mostrar o gráfico "Gasto por mês" com uma barra por mês do período (`mm/aaaa`), empilhada por categoria de topo na ordem do AC 5, com zero nos meses sem gasto.
7. WHILE `view=chart` the system SHALL não mostrar a tabela.
8. The system SHALL fazer a soma das barras do gráfico "Gasto por categoria no período" igual ao total do período da tabela (RPTF-14) para o mesmo filtro.
9. WHEN o usuário passa o mouse numa barra ou segmento de categoria mãe com gasto em subcategoria THEN o sistema SHALL mostrar no tooltip o total da mãe e, abaixo, a parte direta da mãe e cada subcategoria, listando só as partes com valor diferente de zero (parte direta zero não aparece), em `R$ 1.234,56`.
10. WHEN o usuário passa o mouse numa barra ou segmento de categoria sem gasto em subcategoria THEN o sistema SHALL mostrar no tooltip só o nome e o valor.
11. IF o JavaScript ou a biblioteca de gráfico não carrega THEN o sistema SHALL mostrar "Ative o JavaScript para ver o gráfico ou use o modo Tabela." no lugar de cada gráfico.
12. IF o período e as categorias filtradas não têm gasto WHILE `view=chart` THEN o sistema SHALL mostrar "Nenhum gasto no período" sem gráfico.
13. The system SHALL entregar os dados dos gráficos já somados no HTML, sem endpoint JSON; o JavaScript só desenha e formata.
14. IF o gráfico "Gasto por mês" tem mais de 8 categorias de topo (contando "Sem categoria") THEN o sistema SHALL manter as 7 primeiras na ordem do AC 5 e somar as demais no segmento "Outras", com tooltip listando cada categoria agrupada com valor diferente de zero naquele mês.

**Independent Test**: com o cenário do P1, abrir `/reports?view=chart&from=2026-07&to=2026-09`, ver os dois gráficos desenhados, passar o mouse na barra Mercado e ver a quebra Mercado/Hortifruti; clicar "Tabela" e ver o mesmo período.

---

## Edge Cases

- IF a única transação do período é transferência ou receita THEN o sistema SHALL mostrar "Nenhum gasto no período" (RPTF-19).
- IF uma categoria tem gasto líquido zero em todos os meses do período THEN o sistema SHALL omitir a linha (regra REP-25 da slice `reports`); IF ela só soma zero entre meses (ex.: -R$ 1,00 num mês e +R$ 1,00 em outro) THEN o sistema SHALL manter a linha, com Total `R$ 0,00`.
- WHEN o período tem um só mês THEN o sistema SHALL mostrar uma coluna de mês e a coluna Total com o mesmo valor.
- IF a categoria filtrada é de tipo `transfer` ou `income` THEN o sistema SHALL ignorá-la (RPTF-08).

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| RPTF-01 | P1: formulário | T5 | Implementing |
| RPTF-02 | P1: período default | T1 | Implementing |
| RPTF-03 | P1: meses do intervalo | T2 | Implementing |
| RPTF-04 | P1: mês inválido | T1 | Implementing |
| RPTF-05 | P1: um limite só | T1 | Implementing |
| RPTF-06 | P1: troca from/to | T1 | Implementing |
| RPTF-07 | P1: corte em 24 meses | T1 | Implementing |
| RPTF-08 | P1: id inválido ignorado | T1 | Implementing |
| RPTF-09 | P1: nenhum id válido | T1 | Implementing |
| RPTF-10 | P1: mãe inclui subcategorias | T1 | Implementing |
| RPTF-11 | P1: subcategoria sozinha | T2 | Implementing |
| RPTF-12 | P1: Sem categoria | T1 | Implementing |
| RPTF-13 | P1: escopo da soma | T2 | Implementing |
| RPTF-14 | P1: coluna Total | T2 | Implementing |
| RPTF-15 | P1: negativo | T3 | Implementing |
| RPTF-16 | P1: formulário preenchido | T4 | Implementing |
| RPTF-17 | P1: limpar filtros | T4 | Implementing |
| RPTF-18 | P1: sem transações | T3 | Implementing |
| RPTF-19 | P1: período sem gasto | T2 | Implementing |
| RPTF-20 | P1: links inalterados | T3 | Implementing |
| RPTC-01 | P2: links de modo | T7 | Implementing |
| RPTC-02 | P2: modo padrão | T1 | Implementing |
| RPTC-03 | P2: alternar preserva filtro | T7 | Implementing |
| RPTC-04 | P2: filtrar preserva modo | T7 | Implementing |
| RPTC-05 | P2: composição | T9 | Implementing |
| RPTC-06 | P2: evolução | T9 | Implementing |
| RPTC-07 | P2: sem tabela no gráfico | T7 | Implementing |
| RPTC-08 | P2: total igual | T6 | Implementing |
| RPTC-09 | P2: tooltip com subcategorias | T9 | Implementing |
| RPTC-10 | P2: tooltip simples | T9 | Implementing |
| RPTC-11 | P2: sem JavaScript | T9 | Implementing |
| RPTC-12 | P2: gráfico vazio | T7 | Implementing |
| RPTC-13 | P2: dados no HTML | T7 | Implementing |
| RPTC-14 | P2: "Outras" na evolução | T8 | Implementing |

**Coverage:** 34 total, 0 mapped to tasks, 33 unmapped ⚠️

---

## Success Criteria

- [ ] Para `from=2026-07&to=2026-09` e uma categoria, a célula Total × Total da tabela é igual à soma das barras do gráfico de composição.
- [ ] Alternar tabela ↔ gráfico e reaplicar o filtro nunca perde `from`, `to`, `category_ids[]` nem `view`.
- [ ] A jornada Playwright mostra o gráfico desenhado (canvas) após filtrar.
