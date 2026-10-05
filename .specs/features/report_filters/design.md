# Report Filters and Charts Design

**Spec**: `.specs/features/report_filters/spec.md`
**Status**: Approved

Approach já escolhido na discovery (`.design/relatorios-filtros-graficos.md`, Shape): soma no Ruby, dados embutidos no HTML, Chart.js vendorizado desenhado por Stimulus. Conforma com AD-002 (mês de referência), AD-005 (dados do usuário da sessão), AD-006 (Hotwire/Stimulus), AD-010 (sem Node), AD-011 (Playwright em `spec/system`), AD-013 (1 nível de subcategoria).

---

## Architecture Overview

```mermaid
graph TD
    R[GET /reports?from&to&category_ids[]&view] --> C[ReportsController#index]
    C --> F[ReportFilter<br/>normaliza params]
    C --> H[ReportHistory<br/>soma user × filtro]
    F --> H
    H --> V1[_table: linhas hierárquicas + coluna Total]
    H --> G[ReportChart<br/>rola subcategorias na mãe]
    G --> V2[_charts: data-chart-*-value JSON]
    V2 --> J[chart_controller.js<br/>só desenha e formata]
    J --> L[Chart.js UMD vendorizado]
```

---

## Code Reuse Analysis

### Existing Components to Leverage

| Component | Location | How to Use |
| --------- | -------- | ---------- |
| `ReportHistory` | `app/services/report_history.rb` | estender: recebe `ReportFilter`, meses vêm do filtro, soma filtrada, `row_total_cents`, `period_total_cents`; mantém a lógica de linhas stub e ordem por nome |
| `MonthlyReport.initial_month_for` | `app/services/monthly_report.rb:6` | `to` default (RPTF-02) |
| `Transaction.spending` | `app/models/transaction.rb:21` | base da soma (expense + sem categoria) |
| `Category#self_and_subcategory_ids` | `app/models/category.rb:37` | expandir mãe selecionada (RPTF-10) |
| `Category.grouped_for` | `app/models/category.rb:27` | opções do painel, filtradas para `expense` |
| `disclosure_controller.js` | `app/javascript/controllers/disclosure_controller.js` | abrir/fechar o painel "Categorias" |
| `table_tag`, `empty_state_tag`, `link_button_tag`, `button_classes`, `money`, `month_param`, `spending_transactions_path` | `app/helpers/` | tabela, estados vazios, formato, links de célula |
| formulário GET de `/transactions` | `app/views/transactions/index.html.erb:5-48` | classes de campo/label e layout do filtro |
| `TransactionsController::UNCATEGORIZED` (`"none"`) | `app/controllers/transactions_controller.rb:4` | mesmo literal para "Sem categoria" no filtro |

### Integration Points

| System | Integration Method |
| ------ | ------------------ |
| Rotas | nenhuma mudança; `resources :reports, only: %i[ index show ]` já existe |
| importmap | novo `pin "chart.js", to: "chart.umd.min.js"` + arquivo em `vendor/javascript/` |
| Sidebar | link "Relatórios" já aponta para `/reports` |

---

## Components

### ReportFilter

- **Purpose**: transformar os params de `/reports` no período e no filtro de categorias efetivos (RPTF-02..12, RPTC-02).
- **Location**: `app/services/report_filter.rb`
- **Interfaces**:
  - `ReportFilter.new(user, params, today: Date.current)`
  - `from`, `to` → `Date` (dia 1), já com default, troca e corte em 24 meses
  - `months` → `Array<Date>` de `from` a `to`
  - `selected_category_ids` → ids válidos escolhidos (expense, do usuário), sem expansão — para marcar checkboxes
  - `uncategorized_selected?` → `none` presente
  - `filtering_categories?` → algum valor válido em `category_ids[]`
  - `category_ids` → ids expandidos (mãe + subcategorias), `nil` quando sem filtro
  - `include_uncategorized?` → `true` sem filtro, ou com `none`
  - `view` → `"table"` | `"chart"`; `chart?`
  - `to_params(view: self.view)` → `{ from:, to:, category_ids: [...], view: }` com valores efetivos (RPTC-03, links)
- **Dependencies**: `user`, `MonthlyReport.initial_month_for`, `Transaction.month_from_param`
- **Reuses**: `month_from_param`, `self_and_subcategory_ids`
- Constantes: `DEFAULT_MONTHS = 12`, `MAX_MONTHS = 24`, `VIEWS = %w[ table chart ]`.

### ReportHistory (estendido)

- **Purpose**: somar gasto do usuário por categoria × mês dentro do filtro e expor as linhas da tabela.
- **Location**: `app/services/report_history.rb`
- **Interfaces** (novas ou alteradas):
  - `ReportHistory.new(user, filter)` — assinatura muda; `MONTHS` sai
  - `months` → `filter.months` (contíguos, RPTF-03)
  - `rows` → como hoje (mãe, subcategorias, stub, "Sem categoria" por último)
  - `cell_cents(category, month)` → inalterado
  - `total_cents(month)` → inalterado
  - `row_total_cents(category)` → soma da linha no período, `nil` para linha stub (RPTF-14)
  - `period_total_cents` → soma de todas as células (RPTF-14, RPTC-08)
  - `empty?` → nenhuma linha com gasto (RPTF-19)
- **Dependencies**: `ReportFilter`
- **Reuses**: `Transaction.spending`, consulta agrupada atual. Filtro de categoria vira `where(category_id: ids + ([nil] if include_uncategorized?))` só quando `filter.category_ids` existe; sem filtro mantém a consulta atual.

### ReportChart

- **Purpose**: entregar os dados dos dois gráficos, com subcategorias somadas na mãe e a quebra para o tooltip (RPTC-05, 06, 08, 09, 10, 13).
- **Location**: `app/services/report_chart.rb`
- **Interfaces**:
  - `ReportChart.new(history)`
  - `composition` → `{ labels: [String], values: [Integer cents], breakdowns: [[{ label:, cents: }]] }`, ordem decrescente de `values`, empate na ordem das linhas (nome do banco)
  - `evolution` → `{ labels: ["mm/aaaa"], datasets: [{ label:, values: [cents por mês], breakdowns: [[{ label:, cents: }] por mês] }] }`, datasets na ordem de `composition`
  - breakdown: vazio quando nenhuma subcategoria da mãe tem valor ≠ 0 naquele total; senão a parte direta da mãe (rótulo = nome da mãe) e cada subcategoria, só entradas ≠ 0
  - grupo "Sem categoria": rótulo `"Sem categoria"`, breakdown vazio
- **Dependencies**: `ReportHistory` (`rows`, `months`, `cell_cents`)
- **Reuses**: a hierarquia já calculada em `ReportHistory#rows` (linha stub = mãe sem gasto direto)

### ReportsController#index

- `@filter = ReportFilter.new(Current.user, params)`; `@history = ReportHistory.new(Current.user, @filter)`; `@chart = ReportChart.new(@history) if @filter.chart?`; `@categories` = opções expense via `Category.grouped_for(Current.user).select(&:expense?)`; `@has_transactions = Current.user.transactions.exists?` (RPTF-18 vs RPTF-19).
- Sem `params.expect`: leitura tolerante, cada parâmetro passa por `ReportFilter` (KD3).

### Views

- `reports/index.html.erb`: título, toggle, filtro, depois `_table` ou `_charts` ou estado vazio.
- `reports/_filter.html.erb`: `form_with url: reports_path, method: :get`; `month_field_tag :from/:to` (`aaaa-mm`); painel `data-controller="disclosure"` com botão "Categorias (n)" e checkboxes `category_ids[]` (mãe, subcategorias indentadas, "Sem categoria" = `none`); `hidden_field_tag :view`; "Filtrar"; "Limpar filtros" → `reports_path(view: @filter.view)`.
- `reports/_view_toggle.html.erb`: links "Tabela" / "Gráfico" para `reports_path(@filter.to_params(view: ...))`, atual com `aria-current="page"`.
- `reports/_table.html.erb`: tabela atual + coluna "Total"; linha "Total" ganha a célula do período.
- `reports/_charts.html.erb`: duas seções com `<h2>` "Gasto por categoria no período" e "Gasto por mês", cada uma com `<div data-controller="chart" data-chart-kind-value="composition|evolution" data-chart-data-value="<%= json %>">` contendo `<canvas>` e o texto de fallback "Ative o JavaScript para ver o gráfico ou use o modo Tabela." (removido pelo controller ao desenhar).

### chart_controller.js

- **Purpose**: desenhar com Chart.js os dados recebidos; não soma nada (RPTC-13).
- **Location**: `app/javascript/controllers/chart_controller.js`
- **Values**: `kind: String`, `data: Object`.
- `connect`: remove fallback, cria `new Chart(canvas, config)`; `disconnect`: `chart.destroy()` (Turbo cache).
- composition: `type: "bar"`, `indexAxis: "y"`; evolution: `type: "bar"`, `scales.x.stacked` e `scales.y.stacked`.
- Valores plotados em reais (`cents / 100`); eixo e tooltip formatam com `Intl.NumberFormat("pt-BR", { style: "currency", currency: "BRL" })`.
- Tooltip: `callbacks.label` → "Nome: R$ x"; `callbacks.afterLabel` → linhas da quebra quando não vazia.
- Cores: paleta categórica da skill `dataviz` (carregar antes de escrever o controller), por índice de série.

---

## Data Models

Nenhuma tabela nova, nenhuma migração.

---

## Error Handling Strategy

| Error Scenario | Handling | User Impact |
| -------------- | -------- | ----------- |
| `from`/`to` malformado | `ReportFilter` usa o default | 200, período default |
| `category_ids[]` com id alheio/inválido/não expense | descartado em `ReportFilter` | 200, sem aquele filtro |
| `view` desconhecido | `"table"` | modo tabela |
| JS/Chart.js não carrega | fallback de texto fica no lugar do canvas | mensagem RPTC-11 |
| Período sem gasto | `history.empty?` | "Nenhum gasto no período" + "Limpar filtros" |

---

## Risks & Concerns

| Concern | Location (file:line) | Impact | Mitigation |
| ------- | -------------------- | ------ | ---------- |
| `bin/importmap pin chart.js` resolve para `ga.jspm.io/npm:chart.js@4.5.1/dist/chart.js`, que importa um chunk relativo (`_/MwoWUuIu.js`) fora do mapa; vendorizado, o import quebra | `config/importmap.rb` | gráfico não carrega | vendorizar `chart.umd.min.js` 4.5.1 (autocontido, 208 KB, inclui `@kurkle/color`); o wrapper UMD com `this` indefinido em módulo grava `globalThis.Chart`; controller faz `import "chart.js"` e usa `window.Chart`. Checado na T de Chart.js com system spec |
| `ReportHistory.new(user)` muda de assinatura | `app/controllers/reports_controller.rb:3`, `spec/services/report_history_spec.rb` | specs atuais quebram | atualizar specs existentes na mesma task; testes de "12 meses com dado" são substituídos pelos de RPTF-02/03 (comportamento muda por decisão KD1) |
| Canvas não é inspecionável em teste | — | tooltip e barras não são assertáveis por DOM | regras da quebra e totais testadas em `ReportChart` e no JSON do request spec; system spec só confirma que o canvas foi desenhado (fallback removido) |
| `spending` usa `left_joins(:category).or(...)`; somar `where(category_id: [.., nil])` precisa ficar dentro do `and` | `app/models/transaction.rb:21` | filtro vaza linhas | aplicar `.where(category_id:)` depois de `.spending` (Arel faz `AND`); spec com transfer + filtro |

---

## Tech Decisions

| Decision | Choice | Rationale |
| -------- | ------ | --------- |
| Onde o filtro mora | `ReportFilter` em `app/services` | SRP: parse/normalização fora do controller e de `ReportHistory`; testável sem request |
| Dados do gráfico | `ReportChart` separado de `ReportHistory` | `ReportHistory` responde a tabela; rolar subcategorias é só do gráfico |
| Pin do Chart.js | UMD vendorizado, não ESM do jspm | ver Risks; sem CDN em runtime |
| Formatação de moeda no gráfico | `Intl.NumberFormat("pt-BR", BRL)` no JS | formato é apresentação; somas continuam no Ruby (RPTC-13) e o resultado bate com `money` (`R$ 1.234,56`, `-R$ 30,00`) |
