# Report Filters and Charts Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/report_filters/spec.md`
**Design**: `.specs/features/report_filters/design.md`
**Status**: Done

---

## Test Coverage Matrix

> Gerado a partir do código, das guidelines e da spec; confirmar antes do Execute.
>
> Guidelines encontradas: `~/.claude/rules/cli.md`, `~/.claude/rules/principles.md`, skill `rails-dev` com exceções da memória (RSpec + FactoryBot, bigint + FK, services), `.specs/STATE.md` (AD-005, AD-009, AD-010, AD-011, AD-013), `.specs/LESSONS.md`.
>
> Lições confirmadas aplicadas: L-007 (cada ramo de falha com teste próprio), L-008 (isolamento com outro usuário antes e depois), L-009 (textos exatos), L-010 (empate por nome, collation do banco), L-017 (negativo `-R$ 30,00`).
>
> Piso: `spec/services/report_history_spec.rb`, `spec/requests/reports_spec.rb`, `spec/system/categorize_modal_spec.rb`, `spec/system/import_format_fields_spec.rb`.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Service (`ReportFilter`, `ReportHistory`, `ReportChart`) | unit | Todo ramo; 1:1 com os ACs de cálculo; cada edge case listado | `spec/services/*_spec.rb` | `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec spec/services` |
| Controller / view | request | `GET /reports`: caminho feliz, cada parâmetro inválido, isolamento com dois usuários, textos exatos, links e JSON embutido | `spec/requests/reports_spec.rb` | `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec spec/requests` |
| Stimulus / importmap | system | fluxo no navegador: painel de categorias filtra; gráfico desenhado (fallback removido, canvas presente) | `spec/system/*_spec.rb` | `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec spec/system` |

## Gate Check Commands

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | Tarefas só com service | `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec spec/services` |
| Full | Tarefas com request ou system spec | `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec` |
| Build | Fim de fase | `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec` + `docker compose exec -T web bundle exec rubocop` + `docker compose exec -T web bin/brakeman --no-pager -q` |

---

## Execution Plan

### Phase 1: Soma filtrada

```
T1 → T2
```

### Phase 2: Tela filtrada

```
T3 → T4 → T5
```

### Phase 3: Gráficos

```
T6 → T7 → T8 → T9
```

---

## Task Breakdown

### T1: ReportFilter

**What**: service que normaliza `from`, `to`, `category_ids[]` e `view` em período, ids efetivos e params de link.
**Where**: `app/services/report_filter.rb`
**Depends on**: None
**Reuses**: `Transaction.month_from_param`, `MonthlyReport.initial_month_for`, `Category#self_and_subcategory_ids`
**Requirement**: RPTF-02, RPTF-04, RPTF-05, RPTF-06, RPTF-07, RPTF-08, RPTF-09, RPTF-10, RPTF-12, RPTC-02

**Tools**:

- MCP: NONE
- Skill: `rails-dev`

**Done when**:

- [x] Interface do design (`from`, `to`, `months`, `selected_category_ids`, `uncategorized_selected?`, `filtering_categories?`, `category_ids`, `include_uncategorized?`, `view`, `chart?`, `to_params`) implementada
- [x] `spec/services/report_filter_spec.rb` cobre: default 12 meses terminando em `initial_month_for` (com `today:` fixo); `from`/`to` malformados; só um limite; troca; corte em 24 meses (`from` = `to` − 23); id de outro usuário (criado antes e depois do usuário da sessão), id `transfer`/`income`, id inexistente e id não numérico ignorados; nenhum válido = sem filtro; mãe expande subcategorias; subcategoria sozinha não expande para a mãe; `none` liga "Sem categoria"; `view` inválido = `table`; `to_params` com valores efetivos
- [x] Gate check passes: `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec spec/services`

**Tests**: unit
**Gate**: quick

**Commit**: `feat(reports): normalize report period and category filter`

---

### T2: ReportHistory filtrado

**What**: `ReportHistory.new(user, filter)` soma só o período e as categorias do filtro, com meses contíguos, `row_total_cents`, `period_total_cents` e `empty?`.
**Where**: `app/services/report_history.rb`
**Depends on**: T1
**Reuses**: `Transaction.spending`, lógica de linhas stub atual
**Requirement**: RPTF-03, RPTF-10, RPTF-11, RPTF-12, RPTF-13, RPTF-14, RPTF-19

**Tools**:

- MCP: NONE
- Skill: `rails-dev`

**Done when**:

- [x] `MONTHS` removido; `months` vem do filtro
- [x] `spec/services/report_history_spec.rb` atualizado: testes de "12 meses com dado" trocados pelos de meses contíguos (mês sem gasto presente, `cell_cents` nil); filtro por mãe soma subcategorias; subcategoria sozinha deixa a mãe como stub sem o gasto direto; com filtro sem `none` a linha "Sem categoria" some dos totais; com `none` aparece; transfer/income e outro usuário nunca somam; `row_total_cents` (inclusive negativo e nil em stub); `period_total_cents`; `empty?` com só transferência no período
- [x] Gate check passes: `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec spec/services`

**Tests**: unit
**Gate**: quick

**Commit**: `feat(reports): sum report history within the filter period and categories`

---

### T3: Tabela filtrada em GET /reports

**What**: `ReportsController#index` monta `ReportFilter`/`ReportHistory`; a tabela ganha a coluna "Total" e os dois estados vazios.
**Where**: `app/views/reports/index.html.erb`
**Depends on**: None (Phase 1 concluída)
**Reuses**: `table_tag`, `empty_state_tag`, `money`, `spending_transactions_path`
**Requirement**: RPTF-02, RPTF-03, RPTF-13, RPTF-14, RPTF-15, RPTF-18, RPTF-19, RPTF-20

**Tools**:

- MCP: NONE
- Skill: `rails-dev`

**Done when**:

- [x] Controller e view (com partial `_table`) atualizados
- [x] `spec/requests/reports_spec.rb` (`GET /reports`) cobre: colunas de mês do período com coluna "Total" à direita; linha "Total" com o total do período; negativo `-R$ 30,00` na célula e no Total; "Nenhuma transação importada" + "Importar arquivo"; "Nenhum gasto no período" + "Limpar filtros" (só transferência no período); links de cabeçalho e de célula inalterados; outro usuário não soma
- [x] Gate check passes: `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec`

**Tests**: request
**Gate**: full

**Commit**: `feat(reports): show the filtered history with a period total column`

---

### T4: Formulário de filtro

**What**: partial `_filter` com "De", "Até", painel "Categorias" de checkboxes, `view` oculto, "Filtrar" e "Limpar filtros".
**Where**: `app/views/reports/_filter.html.erb`
**Depends on**: T3
**Reuses**: classes do formulário de `transactions/index.html.erb`, `disclosure_controller.js`, `Category.grouped_for`
**Requirement**: RPTF-01, RPTF-04, RPTF-06, RPTF-07, RPTF-08, RPTF-16, RPTF-17

**Tools**:

- MCP: NONE
- Skill: `rails-dev`

**Done when**:

- [x] Formulário `GET` para `/reports` com `month_field_tag` `from`/`to`, checkboxes `category_ids[]` (só `expense`, mãe → subcategorias, "Sem categoria" = `none`), `view` oculto
- [x] Request spec cobre: campos e rótulos exatos; "De"/"Até" com período efetivo (inclusive após troca e após corte em 24 meses); checkboxes marcados só para ids válidos; categoria `transfer` e de outro usuário fora das opções; "Limpar filtros" aponta para `/reports?view=<atual>`; `from=lixo` responde 200
- [x] Gate check passes: `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec`

**Tests**: request
**Gate**: full

**Commit**: `feat(reports): add period and category filter form`

---

### T5: Jornada do filtro no navegador

**What**: system spec que abre o painel "Categorias", marca uma mãe, filtra e vê só a mãe e as subcategorias.
**Where**: `spec/system/report_filter_spec.rb`
**Depends on**: T4
**Reuses**: `spec/system/import_format_fields_spec.rb` (padrão Playwright)
**Requirement**: RPTF-01, RPTF-10, RPTF-16

**Tools**:

- MCP: NONE
- Skill: NONE

**Done when**:

- [x] Painel abre pelo botão (disclosure), checkbox marcado, "Filtrar" leva à URL com `category_ids[]` e a tabela mostra só Mercado e Hortifruti
- [x] Gate check passes: `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec`

**Tests**: system
**Gate**: full

**Commit**: `test(reports): cover the category filter panel in the browser`

---

### T6: ReportChart

**What**: service que transforma `ReportHistory` em dados de composição e evolução, somando subcategorias na mãe, com a quebra do tooltip.
**Where**: `app/services/report_chart.rb`
**Depends on**: None (Phase 2 concluída)
**Reuses**: `ReportHistory#rows`, `#months`, `#cell_cents`
**Requirement**: RPTC-05, RPTC-06, RPTC-08, RPTC-09, RPTC-10

**Tools**:

- MCP: NONE
- Skill: `rails-dev`

**Done when**:

- [x] `composition` e `evolution` no formato do design
- [x] `spec/services/report_chart_spec.rb` cobre: subcategoria somada na mãe; ordem decrescente; empate na ordem por nome; "Sem categoria" como grupo; soma de `composition[:values]` = `history.period_total_cents`; mês sem gasto = 0 em cada dataset; datasets na ordem da composição; breakdown com parte direta + subcategorias ≠ 0; breakdown vazio sem subcategoria com gasto; breakdown por mês na evolução; valor negativo preservado
- [x] Gate check passes: `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec spec/services`

**Tests**: unit
**Gate**: quick

**Commit**: `feat(reports): build chart data rolled up to top-level categories`

---

### T7: Modo gráfico no HTML

**What**: links "Tabela"/"Gráfico" e partial `_charts` com os dados JSON em `data-chart-data-value` e o texto de fallback.
**Where**: `app/views/reports/_charts.html.erb`
**Depends on**: T6
**Reuses**: `ReportFilter#to_params`, `empty_state_tag`
**Requirement**: RPTC-01, RPTC-02, RPTC-03, RPTC-04, RPTC-07, RPTC-11, RPTC-12, RPTC-13

**Tools**:

- MCP: NONE
- Skill: `rails-dev`

**Done when**:

- [x] Partials `_view_toggle` e `_charts`; controller monta `ReportChart` só em `view=chart`
- [x] Request spec cobre: links com `aria-current="page"` no modo atual; hrefs com `from`/`to` efetivos e `category_ids[]` válidos, mudando só `view`; `view=chart` sem tabela, com os dois títulos exatos e JSON igual a `ReportChart`; `view` inválido = tabela; formulário em modo gráfico com `view=chart` oculto; texto exato do fallback; "Nenhum gasto no período" em modo gráfico sem elemento de gráfico
- [x] Gate check passes: `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec`

**Tests**: request
**Gate**: full

**Commit**: `feat(reports): add chart view with embedded chart data`

---

### T8: "Demais categorias" no gráfico de evolução

**What**: `ReportChart#evolution` mantém as 7 primeiras categorias de topo e soma as demais em "Demais categorias" quando há mais de 8.
**Where**: `app/services/report_chart.rb`
**Depends on**: T7
**Reuses**: grupos já ordenados de `ReportChart`
**Requirement**: RPTC-14

**Tools**:

- MCP: NONE
- Skill: `rails-dev`, `dataviz`

**Done when**:

- [x] Com 9 grupos, `evolution[:datasets]` tem 8 entradas: as 7 primeiras na ordem da composição e "Demais categorias" com a soma das demais por mês
- [x] Breakdown de "Demais categorias" por mês lista cada categoria agrupada com valor ≠ 0
- [x] Com exatamente 8 grupos nada é agrupado; `composition` nunca agrupa
- [x] Gate check passes: `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec spec/services`

**Tests**: unit
**Gate**: quick

**Commit**: `feat(reports): fold extra evolution chart categories into Outras` (rótulo renomeado para "Demais categorias" em 3343e2b)

---

### T9: Chart.js e chart_controller

**What**: vendorizar Chart.js 4.5.1 UMD, pin no importmap e controller Stimulus que desenha composição e evolução com tooltip da quebra.
**Where**: `app/javascript/controllers/chart_controller.js`
**Depends on**: T8
**Reuses**: padrão dos controllers existentes; paleta da skill `dataviz`
**Requirement**: RPTC-05, RPTC-06, RPTC-09, RPTC-10, RPTC-11

**Tools**:

- MCP: NONE
- Skill: `dataviz`

**Done when**:

- [x] `vendor/javascript/chart.umd.min.js` (4.5.1) + `pin "chart.js", to: "chart.umd.min.js"`; controller usa `window.Chart`, remove o fallback, destrói o gráfico no `disconnect`
- [x] Composição `indexAxis: "y"`; evolução empilhada; eixo e tooltip em `Intl.NumberFormat("pt-BR", BRL)`; `afterLabel` com a quebra
- [x] `spec/system/report_chart_spec.rb`: com dados, abrir `/reports?view=chart`, ver os dois `canvas` desenhados (largura > 0) e o fallback ausente; clicar "Tabela" e ver a tabela com o mesmo período
- [x] Tooltip (Mercado → Hortifruti) verificado no system spec pela API do Chart.js, e screenshot conferido à mão
- [x] Gate check passes: `docker compose exec -T -e RAILS_ENV=test web bundle exec rspec` + rubocop + brakeman (build)

**Tests**: system
**Gate**: build

**Commit**: `feat(reports): draw report charts with Chart.js`

---

## Phase Execution Map

```
Phase 1 → Phase 2 → Phase 3

Phase 1:  T1 ------→ T2
Phase 2:  T3 ------→ T4 ------→ T5
Phase 3:  T6 ------→ T7 ------→ T8 ------→ T9
```

---

## Task Granularity Check

| Task | Scope | Status |
| ---- | ----- | ------ |
| T1: ReportFilter | 1 service | ✅ Granular |
| T2: ReportHistory filtrado | 1 service | ✅ Granular |
| T3: Tabela filtrada | controller + 1 view (coesos) | ⚠️ OK, coeso |
| T4: Formulário | 1 partial | ✅ Granular |
| T5: System spec do filtro | 1 spec | ✅ Granular |
| T6: ReportChart | 1 service | ✅ Granular |
| T7: Modo gráfico no HTML | 2 partials + linha no controller (coesos) | ⚠️ OK, coeso |
| T8: "Demais categorias" na evolução | 1 método de service | ✅ Granular |
| T9: Chart.js + controller | pin + 1 controller | ⚠️ OK, coeso |

## Diagram-Definition Cross-Check

| Task | Depends On (task body) | Diagram Shows | Status |
| ---- | ---------------------- | ------------- | ------ |
| T1 | None | início da Phase 1 | ✅ Match |
| T2 | T1 | T1 → T2 | ✅ Match |
| T3 | None (fase anterior) | início da Phase 2 | ✅ Match |
| T4 | T3 | T3 → T4 | ✅ Match |
| T5 | T4 | T4 → T5 | ✅ Match |
| T6 | None (fase anterior) | início da Phase 3 | ✅ Match |
| T7 | T6 | T6 → T7 | ✅ Match |
| T8 | T7 | T7 → T8 | ✅ Match |
| T9 | T8 | T8 → T9 | ✅ Match |

## Test Co-location Validation

| Task | Code Layer Created/Modified | Matrix Requires | Task Says | Status |
| ---- | --------------------------- | --------------- | --------- | ------ |
| T1 | Service | unit | unit | ✅ OK |
| T2 | Service | unit | unit | ✅ OK |
| T3 | Controller / view | request | request | ✅ OK |
| T4 | View | request | request | ✅ OK |
| T5 | Stimulus (disclosure existente) | system | system | ✅ OK |
| T6 | Service | unit | unit | ✅ OK |
| T7 | Controller / view | request | request | ✅ OK |
| T8 | Service | unit | unit | ✅ OK |
| T9 | Stimulus / importmap | system | system | ✅ OK |
