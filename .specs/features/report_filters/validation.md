# Report Filters and Charts Validation

## Validation: report_filters - PASS

**Verdict**: PASS
**Date**: 2026-10-04
**Round**: rodada 3 de 3 (a rodada 1 deu FAIL por G1 e M24, e a rodada 2 por G3/M26; ver o histórico abaixo)
**Spec**: `.specs/features/report_filters/spec.md`
**Diff range**: `2492d69..876d07b` (rodada 1: `2492d69..01ad406`; fix da rodada 2: `db9a55f`; fix da rodada 3: `876d07b`). O `vendor/javascript/chart.umd.min.js` (Chart.js 4.5.1 vendorizado) não foi lido. As mudanças não commitadas do usuário (import_formats, components, sidebar, locales, seeds, `layout_spec`, `import_format_fields_spec`) ficam fora do escopo.
**Verifier**: sub-agente independente (autor ≠ verificador), evidence-or-zero

---

## Rodada 3 (`876d07b`)

O `876d07b` fecha o G3. Ele só mexe em testes; o código de produção ficou igual ao da rodada 2. Os 34 ACs e os 4 edge cases agora têm assert no valor exato da spec, e todas as mutações das três rodadas foram mortas.

| Item | Fix em `876d07b` | Evidência | Resultado |
| ---- | ---------------- | --------- | --------- |
| G3 / M26 | `spec/services/report_history_spec.rb:67` - `expect(report.row_total_cents(transport)).to eq(0)`; `spec/requests/reports_spec.rb:281-289` - `expect(rows).to include([ "Lazer", "R$ 1,00", "-R$ 1,00", "", "R$ 0,00" ])` (−100 em 07, +100 em 08) | M26 (`cells.sum.nonzero? if cells.any?` em `app/services/report_history.rb:21`) roda de novo num worktree limpo em `876d07b`: **Killed** em `report_history_spec.rb:54` e em `reports_spec.rb:281` | ✅ Resolvido |

**Edge case do SP1, agora com a evidência completa**: zero em todos os meses → linha omitida (`spec/services/report_history_spec.rb` "leaves out a row whose net spending is zero in every month", `spec/requests/reports_spec.rb` "hides a category whose net spending is zero in every month"); soma zero só entre meses → a linha fica com Total `R$ 0,00` (`reports_spec.rb:281-289`, `report_history_spec.rb:67`). ✅

### Discrimination Sensor (rodada 3)

O sensor rodou num worktree `git worktree add --detach tmp/verify-wt 876d07b`, com `tailwindcss:build` antes. O baseline do worktree passou com 105 exemplos e 0 falhas. Depois, o worktree voltou ao estado original e foi removido com `remove --force` + `prune`. O porcelain do repositório real ficou idêntico ao baseline da rodada 3.

| # | File:line | Mutation | Killed? |
| - | --------- | -------- | ------- |
| M26 | `app/services/report_history.rb:21` | `cells.sum if cells.any?` → `cells.sum.nonzero? if cells.any?` | ✅ Killed (`report_history_spec.rb:54`, `reports_spec.rb:281`) |

**Total das três rodadas**: 27 mutações distintas (M1 a M27), e todas morrem no estado final. O M24 sobreviveu na rodada 1 e morre depois de `db9a55f`. O M26 sobreviveu na rodada 2 e morre depois de `876d07b`. Os demais morreram na rodada em que rodaram, e os testes que os mataram continuam no código. **PASS ✅**

### Gate Check (rodada 3)

- **Working tree real** (`docker compose run --rm -T -e RAILS_ENV=test web bundle exec rspec`): 633 exemplos, 1 falha. É `spec/system/categories_dropdown_spec.rb:4`, causada pelo WIP do sidebar do usuário, fora do escopo.
- **`876d07b` limpo, os 6 arquivos da feature**: 105 exemplos, 0 falhas
- **RuboCop**: 156 files inspected, no offenses detected
- **Brakeman** (`bundle exec brakeman --no-pager -q --no-exit-on-warn`): Errors 0, Security Warnings 0. O `bin/brakeman` sai com exit 5 só pelo `--ensure-latest`, uma questão de ambiente.
- **Test count**: 566 antes da feature → 633 agora (+67)

### Requirement Traceability (final)

| Requirement | Previous Status | New Status |
| ----------- | --------------- | ---------- |
| RPTF-01..RPTF-20 | Implementing | ✅ Verified |
| RPTC-01..RPTC-14 | Implementing | ✅ Verified |

### Resumo final

**Overall**: ✅ Ready
**Spec-anchored check**: 34/34 ACs com o valor da spec; 0 spec-precision gaps em aberto (SP1 e SP2 resolvidos em `db9a55f`)
**Sensor**: 27/27 mutações mortas no estado final
**Gate**: 105/0 na feature; 633 exemplos no working tree, com 1 falha fora do escopo (`categories_dropdown_spec.rb:4`, WIP do usuário); RuboCop e Brakeman limpos

---

## Rodada 2 (histórico, `db9a55f`)

O `db9a55f` fecha os quatro itens da rodada 1 (G1, G2/M24, SP1, SP2) e a nota N1. Mas a nova redação do edge case do SP1 define um resultado preciso, "manter a linha, com Total `R$ 0,00`", e nenhum teste o afirma. O mutante M26 prova isso: ele sobrevive. Pela regra de surviving mutant, a rodada 2 também é **FAIL**. Falta um assert, e o código de produção continua correto.

### Itens da rodada 1

| Item | Fix em `db9a55f` | Evidência na rodada 2 | Resultado |
| ---- | ---------------- | --------------------- | --------- |
| G1 | `spec/system/report_filter_spec.rb:30-34` - o segundo clique em "Categorias" e os asserts de checkbox ficam dentro de `within("form[action='#{reports_path}']")` | worktree limpo em `db9a55f`, cujo sidebar commitado ainda tem o botão "Categorias" (`_sidebar.html.erb:29`): os 6 arquivos da feature dão **104 exemplos, 0 falhas** | ✅ Resolvido |
| G2 / M24 | `spec/system/report_chart_spec.rb:45-50` - categoria só com estorno "Lazer" (+3000 em 08/2026); `eq([ "Lazer: -R$ 30,00" ])` na composição (índice 2) e na evolução (dataset 2, mês 1); dados desenhados `eq([ 20, 17, -30 ])`; Total da tabela `"R$ 7,00"` em `:56` | M24 (`Math.abs(cents)` em `chart_controller.js:19`) roda de novo: **Killed** em `report_chart_spec.rb:45` (`expected: ["Lazer: -R$ 30,00"]`, `got: ["Lazer: R$ 30,00"]`) | ✅ Resolvido |
| N1 | `app/javascript/controllers/chart_controller.js:27-28` - o `hidden = true` agora vem depois de `new window.Chart` | M27 (remove o `hidden = true`): Killed em `report_chart_spec.rb:24` (`have_no_text` do fallback) | ✅ Resolvido |
| SP1 | `spec.md` Edge Cases: zero em todos os meses → omitir (REP-25); soma zero só entre meses → manter, com Total `R$ 0,00` | manter a linha: `spec/services/report_history_spec.rb:225,227` - `rows eq([ transport ])`, `cell_cents(transport, month(9)) eq(-100)`. O Total `R$ 0,00` não tem assert (M26 sobrevive) | ⚠️ Spec resolvida; teste incompleto → G3 |
| SP2 | `spec.md` RPTC-09: "listando só as partes com valor diferente de zero (parte direta zero não aparece)" | `spec/services/report_chart_spec.rb:78` - `breakdowns eq([ [ { label: "Hortifruti", cents: 700 } ] ])` | ✅ Resolvido |

### Discrimination Sensor (rodada 2)

O sensor rodou num worktree `git worktree add --detach tmp/verify-wt db9a55f`, com `bin/rails tailwindcss:build` rodado antes. O baseline do worktree passou com 104 exemplos e 0 falhas. Cada mutante voltou ao estado original com `git checkout -- .`, e o worktree foi removido no fim com `remove --force` + `prune`. O porcelain do repositório real ficou idêntico ao baseline da rodada 2.

| # | File:line | Mutation | Killed? |
| - | --------- | -------- | ------- |
| M22 | `app/javascript/controllers/chart_controller.js:52` | `afterLabel` da composição → `[]` | ✅ Killed (system `report_chart_spec.rb:4`) |
| M23 | `app/javascript/controllers/chart_controller.js:87` | `afterLabel` da evolução → `[]` | ✅ Killed (system `report_chart_spec.rb:4`) |
| M24 | `app/javascript/controllers/chart_controller.js:19` | `money` com `Math.abs(cents)` | ✅ Killed (`report_chart_spec.rb:45`) |
| M26 | `app/services/report_history.rb:21` | `cells.sum if cells.any?` → `cells.sum.nonzero? if cells.any?` (uma linha com soma zero mostra Total vazio em vez de `R$ 0,00`) | ❌ **Survived** (104 exemplos, 0 falhas) → Fix 4 |
| M27 | `app/javascript/controllers/chart_controller.js:28` | remove `this.fallbackTarget.hidden = true` | ✅ Killed (`report_chart_spec.rb:24`) |

Os M1 a M21 e o M25 da rodada 1 atingem código que o `db9a55f` não mudou, e os testes que os mataram continuam lá. Por isso não rodaram de novo.

**Resultado da rodada 2 (histórico)**: rodada 2 com 4/5 killed (M26 sobrevive); somando as duas rodadas, 25 de 27 mutações distintas foram mortas. FAIL ❌

### Gate Check (rodada 2)

- **Working tree real** (`docker compose run --rm -T -e RAILS_ENV=test web bundle exec rspec`): 632 exemplos, 1 falha. É `spec/system/categories_dropdown_spec.rb:4`, causada pelo WIP do sidebar do usuário, fora do escopo.
- **`db9a55f` limpo, os 6 arquivos da feature**: 104 exemplos, 0 falhas
- **RuboCop**: 156 files inspected, no offenses detected
- **Brakeman** (`bundle exec brakeman --no-pager -q --no-exit-on-warn`): Errors 0, Security Warnings 0. O `bin/brakeman` sai com exit 5 só pelo `--ensure-latest`, uma questão de ambiente.
- **Test count**: 632. É igual à rodada 1, porque o `db9a55f` só acrescenta asserts em exemplos que já existiam.

### Fix 4: assert do Total `R$ 0,00` numa linha com soma zero entre meses (G3, M26)

- **Root cause**: o edge case reescrito no SP1 pede "manter a linha, com Total `R$ 0,00`". `spec/services/report_history_spec.rb:215-227` afirma que a linha fica, mas não afirma o Total. Uma regressão que esconda o Total zero (`row_total_cents` devolvendo `nil`) passa em todos os testes.
- **Fix task**: no exemplo `report_history_spec.rb:215`, acrescentar `expect(report.row_total_cents(transport)).to eq(0)`. De preferência, também um request spec em `GET /reports` com uma categoria −R$ 1,00 num mês e +R$ 1,00 em outro, assertando a linha exata (por exemplo `[ "<Nome>", "R$ 1,00", "-R$ 1,00", "R$ 0,00" ]`), que cobre a view `_table.html.erb:13-15`.
- **Verify**: com o M26 de novo (`cells.sum.nonzero?`), o exemplo novo falha.
- **Done when**: o M26 morre.
- **Priority**: Minor

### Resumo da rodada 2

**Spec-anchored check**: 34/34 ACs; SP1 e SP2 resolvidos na spec; o edge case do SP1 tem o assert do Total `R$ 0,00` faltando (G3).
**Sensor**: 4/5 na rodada 2 (M26 sobrevive)
**Gate**: 104/0 na feature em `db9a55f`; 632/1 no working tree, com a falha fora do escopo; RuboCop e Brakeman limpos.
**Next steps**: Fix 4 (um assert) e depois a rodada 3.

---

## Rodada 1 (histórico, `01ad406`)

Os 34 ACs têm evidência `file:line` com o valor da spec. O código de produção está correto em tudo o que a spec define com precisão. O FAIL vem de dois problemas de teste:

1. **G1, o gate fica vermelho no commit `01ad406`.** `spec/system/report_filter_spec.rb:30` faz `find("button", text: "Categorias")` sem escopo. No sidebar commitado (`08a0611`, `app/views/components/_sidebar.html.erb:29`) existe outro botão "Categorias", o do dropdown. Por isso o teste falha no worktree limpo em `01ad406` com `Capybara::Ambiguous: Ambiguous match, found 2 elements matching visible css "button" with text "Categorias"`. No working tree real ele passa só porque o WIP não commitado do usuário no sidebar tirou esse botão. Se o usuário descartar o WIP, ou se a feature for integrada sem ele, o gate quebra.
2. **G2, o mutante M24 sobreviveu.** O tooltip de valor negativo (`-R$ 30,00`, linha "Valor negativo" da tabela de Assumptions, L-017) não tem assert no navegador.

Os dois têm fix de uma linha no spec ou de um exemplo novo. O código de produção não muda.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1 | ✅ Done | `3d2131f`; `spec/services/report_filter_spec.rb` |
| T2 | ✅ Done | `d6ad22f`; `spec/services/report_history_spec.rb` |
| T3 | ✅ Done | `fdf687d`; `spec/requests/reports_spec.rb:180-339` |
| T4 | ✅ Done | `d6d9c28`; `spec/requests/reports_spec.rb:341-419` |
| T5 | ⚠️ Partial | `94de1aa`; `spec/system/report_filter_spec.rb:30` falha em `01ad406` (G1) |
| T6 | ✅ Done | `9513a5d`; `spec/services/report_chart_spec.rb:25-124` |
| T7 | ✅ Done | `c408aac`; `spec/requests/reports_spec.rb:421-500` |
| T8 | ✅ Done | `f857e5c`; `spec/services/report_chart_spec.rb:126-165` |
| T9 | ⚠️ Partial | `01ad406`; tooltip negativo sem teste (G2, M24 sobrevive) |

---

## Spec-Anchored Acceptance Criteria

### P1: Filtrar o histórico por período e categorias

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| RPTF-01 | formulário `GET` com "De", "Até", botão "Categorias" que abre o painel, "Filtrar", "Limpar filtros" | `spec/requests/reports_spec.rb:355-363` - `form[action=?][method=get]`, `label[for=from]` text `"De"`, `label[for=to]` text `"Até"`, `button[type=button][aria-controls=report_categories]` text `"Categorias"`, `input[type=submit][value=?] "Filtrar"`, `a[href=?] reports_path(view: "table")` text `"Limpar filtros"`; o painel abrindo: `spec/system/report_filter_spec.rb:184-188` (`have_no_field("Mercado", visible: :visible)`, depois `check "Mercado"`) | ✅ PASS (a evidência de request basta; a evidência de sistema está quebrada em `01ad406`, ver G1) |
| RPTF-02 | sem `from`/`to`: 12 meses consecutivos que terminam em `initial_month_for` | `spec/services/report_filter_spec.rb:22-23` - `eq([ month(2025, 11), month(2026, 10) ])`, `months eq((0..11).map ...)`; `:29` (mês corrente sem dado → último mês com dado); `spec/requests/reports_spec.rb:208-210` - `months_in_header eq(%w[10/2025 ... 09/2026] + ["Total"])` | ✅ PASS |
| RPTF-03 | todos os meses de `from` a `to`, inclusive, em ordem cronológica, célula vazia sem gasto | `spec/services/report_filter_spec.rb:35` - `eq([ month(2026, 7), month(2026, 8), month(2026, 9) ])`; `spec/requests/reports_spec.rb:197` - `eq([ "07/2026", "08/2026", "09/2026", "Total" ])`; `:236-239` - mês sem gasto como coluna com célula `""` | ✅ PASS |
| RPTF-04 | mês inválido → 200 com o default daquele limite | `spec/services/report_filter_spec.rb:39-40` - `"2026-13"`/`"lixo"` → `eq([ month(2025, 11), month(2026, 10) ])`; `spec/requests/reports_spec.rb:408-410` - `have_http_status(:ok)`, `from` `"2025-09"`, `to` `"2026-08"` | ✅ PASS |
| RPTF-05 | só um limite → o outro usa o default | `spec/services/report_filter_spec.rb:44` - `from: "2026-03"` → `[ 2026-03, 2026-10 ]`; `:48` - `to: "2026-12"` → `[ 2025-11, 2026-12 ]` | ✅ PASS |
| RPTF-06 | `from` > `to` → troca | `spec/services/report_filter_spec.rb:52-53` - `eq([ month(2026, 7), month(2026, 9) ])`; `spec/requests/reports_spec.rb:392-393` - `from` `"2026-07"`, `to` `"2026-09"` | ✅ PASS |
| RPTF-07 | > 24 meses → os 24 que terminam em `to`; "De" com o mês ajustado | `spec/services/report_filter_spec.rb:59-60` - `eq([ month(2024, 10), month(2026, 9) ])`, `months.size eq(24)`; `:64` (exatamente 24 mantém); `spec/requests/reports_spec.rb:399-400` - `input[name=from][value=?] "2024-10"`, `thead th size eq(26)` | ✅ PASS |
| RPTF-08 | id que não é `none` nem `expense` do usuário → ignorado, 200 | `spec/services/report_filter_spec.rb:109` - outro usuário (criado antes e depois, L-008) → `eq([ transport.id ])`; `:116` - `transfer`/`income` → `filtering_categories? be(false)`; `:120-124` - `"999999"`, `"abc"`, `""`; `:128` - valor que não é lista; `spec/requests/reports_spec.rb:381-386` - só os válidos marcados | ✅ PASS |
| RPTF-09 | nenhum id válido → todas as `expense` e "Sem categoria" | `spec/services/report_filter_spec.rb:122-124` - `filtering_categories? be(false)`, `category_ids be_nil`, `include_uncategorized? be(true)`; o caminho sem filtro em `ReportHistory`: `spec/services/report_history_spec.rb:199` - `eq([ groceries, transport, nil ])` | ✅ PASS |
| RPTF-10 | mãe → soma mãe + subcategorias | `spec/services/report_filter_spec.rb:83` - `contain_exactly(groceries.id, produce.id)`; `spec/services/report_history_spec.rb:320-321` - `rows eq([ groceries, fruits ])`, `total_cents eq(1200)` (sem Transporte, "Sem categoria" nem transfer) | ✅ PASS |
| RPTF-11 | só a subcategoria → linha dela e a mãe como stub, sem o gasto direto da mãe | `spec/services/report_history_spec.rb:327-330` - `rows eq([ groceries, fruits ])`, `cell_cents(groceries, ...) be_nil`, `row_total_cents(groceries) be_nil`, `total_cents eq(200)`; `spec/services/report_filter_spec.rb:87` - `eq([ produce.id ])` | ✅ PASS |
| RPTF-12 | `none` inclui "Sem categoria"; um id válido sem `none` omite a linha e o gasto dos totais | `spec/services/report_history_spec.rb:336-337` - `rows eq([ transport ])`, `period_total_cents eq(300)`; `:343-344` - `rows eq([ transport, nil ])`, `eq(350)`; `:348` - só `none` → `eq([ nil ])` | ✅ PASS |
| RPTF-13 | só transações do usuário, `expense` ou sem categoria, por mês de referência | `spec/services/report_history_spec.rb:299-302` (outro usuário fora; `total_cents eq(100)`, `eq(0)`); `:354` - id de transfer → `period_total_cents eq(1550)` (sem os 9000); `spec/requests/reports_spec.rb:258` - `rows.last eq([ "Total", "R$ 70,00", "R$ 65,00", "-R$ 30,00", "R$ 105,00" ])` com outro usuário no mês | ✅ PASS |
| RPTF-14 | coluna "Total" à direita com a soma da linha; na linha "Total", a soma do período | `spec/requests/reports_spec.rb:216-221` - `[ "Mercado", "", "R$ 40,00", "-R$ 30,00", "R$ 10,00" ] ... [ "Total", "R$ 70,00", "R$ 65,00", "-R$ 30,00", "R$ 105,00" ]`; `spec/services/report_history_spec.rb:367-371` | ✅ PASS |
| RPTF-15 | negativo `-R$ 30,00` na célula e no Total | `spec/requests/reports_spec.rb:227-230` - `[ "Mercado", "-R$ 30,00", "-R$ 30,00" ]`, `[ "Total", "-R$ 30,00", "-R$ 30,00" ]` | ✅ PASS |
| RPTF-16 | "De"/"Até" com o período efetivo; checkboxes válidos marcados | `spec/requests/reports_spec.rb:357,359` (valores), `:392-393` (após a troca), `:399` (após o corte); `:383-386` - `checkbox(groceries.id)["checked"] eq("checked")`, `checkbox("none")` marcado, `fruits`/`transport` `be_nil` | ✅ PASS |
| RPTF-17 | "Limpar filtros" → `/reports` sem `from`/`to`/`category_ids[]`, mantendo `view` | `spec/requests/reports_spec.rb:362` - `a[href=?] reports_path(view: "table")`; `:417` - `reports_path(view: "chart")` | ✅ PASS |
| RPTF-18 | sem transações → "Nenhuma transação importada" + "Importar arquivo" | `spec/requests/reports_spec.rb:508-512` - `p` text `"Nenhuma transação importada"`, `a[href=?] new_import_path` text `"Importar arquivo"`, `table count: 0` (com outro usuário que tem transação) | ✅ PASS |
| RPTF-19 | tem transações, mas o filtro não tem gasto → "Nenhum gasto no período" + "Limpar filtros" | `spec/requests/reports_spec.rb:315-320` - `have_http_status(:ok)`, `p` text `"Nenhum gasto no período"`, `a[href=?] reports_path(view: "table")` text `"Limpar filtros"`, `table count: 0`; `:328` (só transferência) | ✅ PASS |
| RPTF-20 | cabeçalho → `/reports/aaaa-mm`; célula → `/transactions?month=&category_id=` ou `uncategorized=1` | `spec/requests/reports_spec.rb:198-200` - `thead th a[href=?] report_path(segment)`; `:276-278` - `transactions_path(month:, category_id:)` e `transactions_path(uncategorized: 1, month:)`; `:307-309` (subcategoria) | ✅ PASS |

### P2: Ver o relatório em gráficos

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| RPTC-01 | links "Tabela" e "Gráfico", modo atual com `aria-current="page"` | `spec/requests/reports_spec.rb:444-445` - `a[aria-current=page]` text `"Tabela"`, `a:not([aria-current])` text `"Gráfico"`; `:469` - `aria-current=page` em "Gráfico" no modo gráfico | ✅ PASS |
| RPTC-02 | `view` ausente ou diferente de `chart` → tabela | `spec/services/report_filter_spec.rb:134,143` - `eq("table")` (padrão e `"pizza"`); `spec/requests/reports_spec.rb:446-447`, `:453-454` - `assert_select "table"`, sem `[data-controller=chart]` | ✅ PASS |
| RPTC-03 | o link leva `from`/`to` efetivos e `category_ids[]` válidos, e muda só `view` | `spec/requests/reports_spec.rb:460-461` - `a[href=?] reports_path(from: "2026-07", to: "2026-08", category_ids: [ groceries.id.to_s, "none" ], view: "chart")` (entrada trocada com `"999999"`); `spec/services/report_filter_spec.rb:151-158`; `spec/system/report_chart_spec.rb:245-249` (o clique em "Tabela" mantém o período) | ✅ PASS |
| RPTC-04 | filtrar em modo gráfico mantém `view=chart` | `spec/requests/reports_spec.rb:416`, `:491` - `form input[type=hidden][name=view][value=chart]` | ✅ PASS |
| RPTC-05 | "Gasto por categoria no período": uma barra por categoria de topo (subcategorias somadas) e "Sem categoria", decrescente, empate por nome do banco | `spec/services/report_chart_spec.rb:34-35` - `labels eq([ "Transporte", "Mercado", "Sem categoria" ])`, `values eq([ 2000, 1700, 150 ])`; `:42` - empate → `eq([ "Lazer", "Transporte" ])`; `spec/requests/reports_spec.rb:471,475-479` - título exato e o JSON embutido | ✅ PASS |
| RPTC-06 | "Gasto por mês": uma barra por mês (`mm/aaaa`), empilhada na ordem do AC 5, zero sem gasto | `spec/services/report_chart_spec.rb:98-102` - `labels eq([ "07/2026", "08/2026", "09/2026" ])`, `[ [ "Transporte", [ 0, 2000, 0 ] ], [ "Mercado", [ 1000, 0, 700 ] ] ]`; `spec/requests/reports_spec.rb:472` - título exato | ✅ PASS (o empilhamento `stacked: true` em `chart_controller.js:92-93` não tem assert; ver nota N2) |
| RPTC-07 | em modo gráfico, sem tabela | `spec/requests/reports_spec.rb:470` - `assert_select "table", count: 0`; `spec/system/report_chart_spec.rb:229` - `have_no_css("table")` | ✅ PASS |
| RPTC-08 | soma das barras de composição = total do período da tabela | `spec/services/report_chart_spec.rb:53` - `composition[:values].sum eq(report.period_total_cents)` (com negativo e "Sem categoria"); `spec/system/report_chart_spec.rb:241-242,249` - 17 + 20 = `"R$ 37,00"` no Total da tabela | ✅ PASS |
| RPTC-09 | tooltip de mãe com subcategoria: total da mãe e, abaixo, a parte direta e cada subcategoria ≠ 0, em `R$ 1.234,56` | `spec/system/report_chart_spec.rb:241` - `eq([ "Mercado: R$ 17,00", "  Mercado: R$ 10,00", "  Hortifruti: R$ 7,00" ])`; `:243` (segmento de evolução) - `eq([ "Mercado: R$ 7,00", "  Hortifruti: R$ 7,00" ])`; `spec/services/report_chart_spec.rb:70-72,78,110-114` | ✅ PASS (⚠️ SP2: o que fazer com a parte direta zero) |
| RPTC-10 | tooltip sem subcategoria: só nome e valor | `spec/system/report_chart_spec.rb:242` - `eq([ "Transporte: R$ 20,00" ])`; `spec/services/report_chart_spec.rb:86` - `breakdowns eq([ [], [] ])` | ✅ PASS |
| RPTC-11 | sem JS ou sem biblioteca → "Ative o JavaScript para ver o gráfico ou use o modo Tabela." no lugar de cada gráfico | `spec/requests/reports_spec.rb:485` - `[data-controller=chart] p`, text exato, `count: 2`; `spec/system/report_chart_spec.rb:223` - `have_no_text(...)` com JS | ✅ PASS (nota N1) |
| RPTC-12 | sem gasto em modo gráfico → "Nenhum gasto no período", sem gráfico | `spec/requests/reports_spec.rb:497-498` - `p` text `"Nenhum gasto no período"`, `[data-controller=chart] count: 0` | ✅ PASS |
| RPTC-13 | dados já somados no HTML, sem endpoint JSON | `spec/requests/reports_spec.rb:473-479` - `data-chart-data-value` igual a `ReportChart` e aos valores literais `[ 2000, 1700 ]`; o diff não mexe em `config/routes.rb` | ✅ PASS |
| RPTC-14 | > 8 grupos de topo → as 7 primeiras na ordem do AC 5 e o resto em "Demais categorias", com tooltip listando cada agrupada ≠ 0 no mês | `spec/services/report_chart_spec.rb:136-142` - `labels eq(nine.first(7).map(&:name) + [ ReportChart::OTHERS_LABEL ])`, `values eq([ 1850, 5, 0 ])`, `breakdowns` por mês; `:150` (total mantido); `:156-157` (8 não agrupa); `:163` (composição nunca agrupa) | ✅ PASS |

**Status**: ✅ 34/34 ACs com evidência e valor da spec; ⚠️ 2 spec-precision gaps (SP1, SP2); ❌ 1 teste quebrado em `01ad406` (G1) e 1 requisito da tabela de Assumptions sem teste (G2).

---

## Edge Cases

- [x] Período só com transferência ou receita → "Nenhum gasto no período": `spec/requests/reports_spec.rb:323-328`; `spec/services/report_history_spec.rb:376-380`.
- [ ] ⚠️ **SP1**: categoria com gasto líquido zero no período inteiro → omitir a linha, "como hoje". A spec se contradiz. "Como hoje" é o REP-25 (`.specs/features/reports/spec.md:33,112`), que omite a linha só quando ela é zero **em todos os meses** da janela. Já "gasto líquido zero no período inteiro" também cobre +100 em 08 e −100 em 09. A implementação segue o REP-25 (`app/services/report_history.rb:42` rejeita célula a célula), e `spec/services/report_history_spec.rb:215-227` fixa isso: Transporte (−100/+100 em meses diferentes) fica, com Total `R$ 0,00`. A spec precisa dizer qual das duas regras vale.
- [x] Um só mês → uma coluna de mês e o Total com o mesmo valor: `spec/requests/reports_spec.rb:227-230`.
- [x] Categoria `transfer`/`income` filtrada → ignorada: `spec/services/report_filter_spec.rb:112-116`; `spec/services/report_history_spec.rb:351-354`; não aparece no painel: `spec/requests/reports_spec.rb:374`.

### Spec-precision gaps

- **SP1** (Edge Cases, linha 141): "zero no período inteiro" ou "zero em todos os meses" (REP-25)? A implementação e o teste seguem o REP-25. Resolver na spec. Não é defeito de código.
- **SP2** (RPTC-09): "a parte direta da mãe e cada subcategoria com valor diferente de zero" não diz se uma parte direta zero aparece como `Mercado: R$ 0,00`. A implementação omite (`app/services/report_chart.rb:79`, teste `spec/services/report_chart_spec.rb:75-79`). É uma leitura razoável, mas a spec não define.

---

## Discrimination Sensor

O sensor rodou num `git worktree add --detach tmp/verify-wt 01ad406`, dentro do repositório montado em `/app/tmp`. O comando foi `docker compose run --rm -T -w /app/tmp/verify-wt -e RAILS_ENV=test web bundle exec rspec <6 arquivos da feature>`, com `bin/rails tailwindcss:build` rodado antes no worktree. Depois de cada mutação, o worktree voltou ao estado original com `git -C tmp/verify-wt checkout -- .`. No fim, `git worktree remove --force` + `git worktree prune`. O `git status --porcelain` do repositório real, comparado por `diff` com o baseline salvo antes, ficou idêntico.

**Baseline do worktree (sem mutação): 104 exemplos, 1 falha.** É `spec/system/report_filter_spec.rb:4` (G1). Essa falha aparece em toda linha abaixo e não conta como morte. Um probe no worktree, trocando a linha 30 por `within("form[action='/reports']") { find("button", text: "Categorias").click }`, deixou o exemplo verde (1 exemplo, 0 falhas). O probe foi revertido.

| # | File:line | Mutation | Killed? (testes que falharam, sem o baseline) |
| - | --------- | -------- | ---------------------------------------------- |
| M1 | `app/services/report_filter.rb:45` | default `months_ago(DEFAULT_MONTHS - 1)` → `months_ago(DEFAULT_MONTHS)` (13 meses) | ✅ Killed (`report_filter_spec.rb:17,26,38,47`; `reports_spec.rb:203,403`) |
| M2 | `app/services/report_filter.rb:47` | remove a troca `from, to = to, from if from > to` | ✅ Killed (`report_filter_spec.rb:51,148`; `reports_spec.rb:389,457`) |
| M3 | `app/services/report_filter.rb:49` | corte `MAX_MONTHS - 1` → `MAX_MONTHS` (25 meses) | ✅ Killed (`report_filter_spec.rb:56`; `reports_spec.rb:396`) |
| M4 | `app/services/report_filter.rb:53` | `@user.categories.expense` → `Category.expense` (aceita id de outro usuário) | ✅ Killed (`report_filter_spec.rb:102`) |
| M5 | `app/services/report_filter.rb:53` | remove `.expense` (aceita transfer/income) | ✅ Killed (`report_filter_spec.rb:112`; `report_history_spec.rb:190`) |
| M6 | `app/services/report_filter.rb:29` | a mãe não expande para as subcategorias (`map(&:id)`) | ✅ Killed (`report_filter_spec.rb:77`; `report_history_spec.rb:156`) |
| M7 | `app/services/report_history.rb:36` | sempre inclui `nil` ("Sem categoria" entra mesmo sem `none`) | ✅ Killed (`report_history_spec.rb:156,163,172`; `reports_spec.rb:243`) |
| M8 | `app/services/report_history.rb:30` | `@user.transactions` → `Transaction` (sem escopo de usuário) | ✅ Killed (`report_history_spec.rb:99,131`; `reports_spec.rb:252`) |
| M9 | `app/services/report_history.rb:21` | Total da linha `cells.sum` → `cells.max` | ✅ Killed (`report_history_spec.rb:198`; `reports_spec.rb:213,243`) |
| M10 | `app/services/report_history.rb:24` | o total do período ignora os negativos | ✅ Killed (`report_history_spec.rb:198`; `report_chart_spec.rb:45`; `reports_spec.rb:213,224,243,252`) |
| M11 | `app/services/report_chart.rb:40` | empate pela ordem inversa do nome (`-index`) | ✅ Killed (`report_chart_spec.rb:38`) |
| M12 | `app/services/report_chart.rb:40` | ordem crescente em vez de decrescente | ✅ Killed (`report_chart_spec.rb:26,56,91,129`; `reports_spec.rb:464`; `report_chart_spec.rb` (system) `:4`) |
| M13 | `app/services/report_chart.rb:78` | quebra para todo grupo com valor (não só com subcategoria) | ✅ Killed (`report_chart_spec.rb:81,105`; `reports_spec.rb:464`; system `report_chart_spec.rb:4`) |
| M14 | `app/services/report_chart.rb:44` | mantém 8 séries + "Demais categorias" (`first(MAX_SERIES)`) | ✅ Killed (`report_chart_spec.rb:129`) |
| M15 | `app/services/report_chart.rb:44` | agrupa já com 8 (`>` → `>=`) | ✅ Killed (`report_chart_spec.rb:153`) |
| M16 | `app/services/report_chart.rb:24` | rótulo do mês `%m/%Y` → `%Y-%m` | ✅ Killed (`report_chart_spec.rb:91`) |
| M17 | `app/views/reports/_table.html.erb:24` | célula Total × Total = total do último mês | ✅ Killed (`reports_spec.rb:213,243,252`; system `report_chart_spec.rb:4`) |
| M18 | `app/views/reports/_view_toggle.html.erb:3` | o link de modo perde o filtro (`reports_path(view: view)`) | ✅ Killed (`reports_spec.rb:457`; system `report_chart_spec.rb:4`) |
| M19 | `app/views/reports/_charts.html.erb:8` | texto do fallback encurtado | ✅ Killed (`reports_spec.rb:482`) |
| M20 | `app/views/reports/index.html.erb:11` | "Limpar filtros" do estado vazio carrega o filtro | ✅ Killed (`reports_spec.rb:312`) |
| M21 | `app/views/reports/_filter.html.erb:28` | checkbox nunca marcado | ✅ Killed (`reports_spec.rb:378`) |
| M22 | `app/javascript/controllers/chart_controller.js:52` | `afterLabel` da composição devolve `[]` | ✅ Killed (system `report_chart_spec.rb:4`, assert `:41`) |
| M23 | `app/javascript/controllers/chart_controller.js:87` | `afterLabel` da evolução devolve `[]` | ✅ Killed (system `report_chart_spec.rb:4`, assert `:43`: got `["Mercado: R$ 7,00"]`) |
| M24 | `app/javascript/controllers/chart_controller.js:19` | `money` usa `Math.abs(cents)` (o tooltip negativo perde o sinal) | ❌ **Survived** (só o baseline falhou) → Fix 2 |
| M25 | `app/views/reports/index.html.erb:13-14` | modo gráfico também desenha a tabela | ✅ Killed (`reports_spec.rb:464`; system `report_chart_spec.rb:4`) |

**Sensor depth**: expandido (25 mutações em `ReportFilter`, `ReportHistory`, `ReportChart`, nas 4 views e no `chart_controller.js`).
**Resultado da rodada 1 (histórico)**: 24/25 killed, 1 survived (M24). FAIL ❌

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ (três services pequenos, sem abstração extra; o controller só orquestra) |
| Surgical changes | ✅ (`/reports/:month` não mudou; o diff só toca arquivos de `reports`, o importmap e o vendor) |
| No scope creep | ✅ |
| Matches patterns | ✅ (services como `MonthlyReport`, `disclosure_controller` reusado, `empty_state_tag`/`table_tag`) |
| Spec-anchored outcome check | ✅ 34/34; ⚠️ SP1, SP2 |
| Per-layer Coverage Expectation met | ⚠️ service 1:1 e request completo (caminho feliz, cada parâmetro inválido, dois usuários, textos exatos, JSON embutido). No system, `report_filter_spec.rb:30` está quebrado em `01ad406` (G1) e falta o tooltip negativo (G2) |
| Every test maps to a spec requirement | ✅ |
| Documented guidelines followed: `~/.claude/rules/principles.md`, `~/.claude/rules/cli.md`, memória rails-dev-exceptions, L-005/L-007/L-008/L-009/L-010/L-017 | ✅ (L-008: `report_filter_spec.rb:102` cria usuários antes e depois; L-010/L-017: empate e negativo cobertos na tabela; o negativo no gráfico fica no G2) |

**Notas (sem fix obrigatório):**

- **N1** (`app/javascript/controllers/chart_controller.js:27-28`): `fallbackTarget.hidden = true` roda antes de `new window.Chart(...)`. Se o import de `chart.js` falhar, o módulo do controller não carrega e o fallback continua visível, o que atende o RPTC-11. Mas se a construção do gráfico lançar exceção, o usuário fica sem gráfico e sem fallback. Esconder o fallback depois do `new Chart` fecha esse caso.
- **N2**: o formato do eixo (`currency.format` em `chart_controller.js:57,93`) e o empilhamento (`stacked: true`) não têm assert. São só de apresentação e não estão em AC numerado.

---

## Gate Check

- **Gate command** (Build, tasks.md): `docker compose run --rm -T -e RAILS_ENV=test web bundle exec rspec` + `docker compose run --rm -T web bundle exec rubocop` + `docker compose run --rm -T web bin/brakeman --no-pager -q` (one-off, porque o `web` está parado)
- **Result (working tree real, com o WIP do usuário)**: 632 exemplos, 1 falha, 0 skipped (57.0 s). A falha é `spec/system/categories_dropdown_spec.rb:4`, causada pelo WIP não commitado do usuário no sidebar. Está **fora do escopo** desta feature.
- **Result (`01ad406` limpo, os 6 arquivos da feature)**: 104 exemplos, **1 falha**: `spec/system/report_filter_spec.rb:4` → `Capybara::Ambiguous: Ambiguous match, found 2 elements matching visible css "button" with text "Categorias"` (G1).
- **RuboCop**: 156 files inspected, no offenses detected (exit 0)
- **Brakeman**: `bin/brakeman --no-pager -q` sai com exit 5 só por causa do `--ensure-latest` ("Brakeman 8.0.6 is not the latest version 8.1.0"), uma questão de ambiente anterior à feature. `bundle exec brakeman --no-pager -q --no-exit-on-warn`: Errors 0, Security Warnings 0.
- **Test count before feature** (`rspec --dry-run` em `2492d69`): 566
- **Test count after feature** (`rspec --dry-run` em `01ad406`): 632
- **Delta**: +66 exemplos. Nenhum assert ficou mais fraco: os testes de "12 meses com dado" de `report_history_spec.rb` foram trocados pelos de meses contíguos, como manda o RPTF-03.
- **Skipped tests**: none
- **Failures**: `report_filter_spec.rb:4` em `01ad406` (G1); `categories_dropdown_spec.rb:4` no working tree (fora do escopo)

---

## Fix Plans

### Fix 1: escopo do `find` no system spec do filtro (G1)

- **Root cause**: `spec/system/report_filter_spec.rb:30` faz `find("button", text: "Categorias").click` fora do `within("form[action=...]")`, que só envolve as linhas 20-24. O sidebar commitado tem um botão "Categorias" (dropdown, `08a0611`), então a busca fica ambígua.
- **Fix task**: envolver a linha 30 em `within("form[action='#{reports_path}']") { ... }`.
- **Verify**: com o sidebar commitado (worktree em `01ad406`), `docker compose run --rm -T -e RAILS_ENV=test web bundle exec rspec spec/system/report_filter_spec.rb` → 1 exemplo, 0 falhas. O probe deste Verifier já confirmou isso.
- **Done when**: o gate passa em `01ad406` + fix, independente do WIP do sidebar.
- **Priority**: Major (gate vermelho no commit)

### Fix 2: tooltip negativo no gráfico (G2, M24)

- **Root cause**: a linha "Valor negativo" da tabela de Assumptions (L-017) pede que "o tooltip mostra `-R$ 30,00`". Nenhum teste de navegador tem um valor negativo no gráfico, por isso `Math.abs` no `money` de `chart_controller.js:19` passa.
- **Fix task**: em `spec/system/report_chart_spec.rb`, criar uma categoria só com estorno (ex.: +3000 em 08) e assertar o tooltip dela, `"<Nome>: -R$ 30,00"`. Também vale assertar que o valor no dataset do Chart.js é negativo (`chart.data.datasets[0].data` contém `-30`), para cobrir "a barra vai para o lado negativo".
- **Verify**: com o M24 de novo (`Math.abs(cents)`), o exemplo falha.
- **Done when**: o M24 morre.
- **Priority**: Minor

### Fix 3 (spec): resolver o SP1 e o SP2

- Reescrever o edge case da linha 141 para "WHEN o gasto líquido é zero em todos os meses do período THEN omitir a linha (REP-25); uma linha que soma zero só no período continua, com Total `R$ 0,00`" (ou a regra oposta, se Daniel preferir, o que exige mudar o código e `report_history_spec.rb:215`).
- No RPTC-09, dizer que a parte direta zero não aparece no tooltip.
- **Priority**: Minor (decisão de spec, sem mudança de código no caminho recomendado)

---

## Requirement Traceability Update

| Requirement | Previous Status | New Status |
| ----------- | --------------- | ---------- |
| RPTF-01 | Implementing | ⚠️ Verified por request; o system spec precisa do Fix 1 |
| RPTF-02..RPTF-20 | Implementing | ✅ Verified (RPTF-16 também tem evidência de sistema dependente do Fix 1) |
| RPTC-01..RPTC-14 | Implementing | ✅ Verified (o tooltip negativo da Assumption L-017 fica pendente do Fix 2) |

---

## Summary

**Overall**: ❌ Not Ready (só correções de teste e de spec; o código de produção está correto)

**Spec-anchored check**: 34/34 ACs com o valor da spec; 2 spec-precision gaps (SP1, SP2)
**Sensor**: 24/25 mutations killed (M24 survived)
**Gate**: working tree com 632 exemplos e 1 falha fora do escopo; `01ad406` limpo com 1 falha da feature (`report_filter_spec.rb:4`); RuboCop 0 offenses; Brakeman 0 warnings

**What works**: normalização do período (default, mês inválido, um limite só, troca, corte em 24) e do filtro de categorias (ids inválidos, outro usuário, transfer/income, mãe → subcategorias, subcategoria sozinha com stub, `none`); coluna e linha Total, inclusive negativas; formulário, links de modo e "Limpar filtros" preservando `view`; gráficos com dados embutidos, ordem decrescente com empate por nome, "Demais categorias" acima de 8 grupos, tooltip com a quebra por subcategoria verificado no navegador.

**Issues found**: G1, o `find` sem escopo em `spec/system/report_filter_spec.rb:30` (Fix 1). G2, o tooltip negativo sem teste, M24 sobrevive (Fix 2). SP1 e SP2 na spec (Fix 3).

**Next steps**: rodar o Fix 1 e o Fix 2 num implementer, decidir o SP1 com Daniel e depois rodar o Verifier de novo (rodada 2 de 3).
