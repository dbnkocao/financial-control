# Reports Validation

## Validation: reports - PASS

**Verdict**: PASS
**Date**: 2026-09-26
**Round**: rodada 0 (primeira verificação) + follow-up REP-24/REP-25 (ver seção no fim)
**Spec**: `.specs/features/reports/spec.md` (REP-01..REP-25; REP-22 = Mês AC 12, REP-23 = Histórico AC 7, REP-24/REP-25 = Edge Cases decididos depois)
**Diff range**: `a28184e..c419fc6` (rodada 0). São 7 commits (T1..T7): `9a6c32d`, `33237b4`, `1989d83`, `0ec14eb`, `931b244`, `8ae461b`, `c419fc6`. Eles mexem em 24 arquivos, com +1328 e −30 linhas. Follow-up: `bf09faf..17aa4fa` (`aa5ee45`, `17aa4fa`).
**Verifier**: sub-agente independente (autor ≠ verificador), evidence-or-zero

O gate de build está verde, com 344 exemplos e nenhuma falha em `17aa4fa`. As 25 exigências têm evidência `file:line` com asserção que bate com o resultado da spec. Na rodada 0 o sensor matou 23/23 mutações; no follow-up, 8/8. Os dois spec-precision gaps da rodada 0 (G1, G2) foram decididos pelo dono da spec e viraram REP-24 e REP-25.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1 | ✅ Done | `9a6c32d`, scope `Transaction.spending` |
| T2 | ✅ Done | `33237b4`, `MonthlyReport` |
| T3 | ✅ Done | `1989d83`, `ReportHistory` |
| T4 | ✅ Done | `0ec14eb`, `/reports/aaaa-mm` |
| T5 | ✅ Done | `931b244`, `GET /` |
| T6 | ✅ Done | `8ae461b`, `/reports` e `nav` |
| T7 | ✅ Done | `c419fc6`, jornada Playwright; AD-011 registrada em `.specs/STATE.md` |

Todas as caixas de "Done when" estão marcadas, e a cobertura abaixo foi rederivada da spec, não das caixas. O cabeçalho do `tasks.md` ainda diz `Status: In Progress`. A decisão de rota do `tasks.md` (`get "reports/:month"`) virou `resources :reports, only: %i[ index show ], param: :month, constraints: ...` em `config/routes.rb:11`, com o mesmo efeito observável (mesmos paths e 404).

---

## Gate Check

- **Gate command**: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"`
- **Exit code**: 0
- **RuboCop**: `122 files inspected, no offenses detected`
- **Brakeman**: `Security Warnings: 0`, "No warnings found"
- **RSpec**: `339 examples, 0 failures`, 0 pending. O system spec faz parte da suíte cheia.
- **System spec isolado** (Independent Test de REP-18): `docker compose run --rm web bundle exec rspec spec/system` → `1 example, 0 failures`
- **Test count before feature** (`rspec --dry-run` em `a28184e`): 288. **After** (`c419fc6`): 339. **Delta**: +51
- **Test integrity**: o único `it` removido é `spec/requests/root_spec.rb` "temporarily redirects to the accounts page", substituído de propósito pelo novo comportamento de `GET /` (T5). Nenhuma asserção existente foi enfraquecida.
- **Deprecation**: 1 aviso de sintaxe implícita de `expect` com `Import::InvalidTransition`. É anterior à feature e fora do diff.

---

## Spec-Anchored Acceptance Criteria

### P1: Gasto por categoria no mês

| Req | Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --------- | -------------------- | ----------------------- | ------ |
| REP-01 | WHEN `GET /` THEN 302 para `/reports/<mês inicial>` | 302; mês corrente se tiver dado; senão o mais recente com dado do usuário; sem dado, o mês corrente | `spec/requests/root_spec.rb:22-23` - `have_http_status(:found)` + `redirect_to("/reports/2026-09")`; `spec/requests/root_spec.rb:34-35` - `redirect_to("/reports/2026-06")` com outro usuário em 07 e 08; `spec/requests/root_spec.rb:43-44` - `redirect_to("/reports/2026-09")` sem dado; `spec/services/monthly_report_spec.rb:136,145,151` - `initial_month_for(...)` `eq(Date.new(2026, 9, 1))` / `eq(Date.new(2026, 6, 1))` / `eq(Date.new(2026, 9, 1))` | ✅ PASS (⚠️ gap G1 para mês futuro) |
| REP-02 | uma linha por categoria `expense` com transações no mês, gasto = −(soma), formato `R$ 1.234,56` | linha "Mercado" `R$ 1.234,56`; categoria sem transação não aparece | `spec/requests/reports_spec.rb:32-36` - `rows eq [["Mercado","R$ 1.234,56"],["Transporte","R$ 40,00"],["Total","R$ 1.274,56"]]`; `spec/services/monthly_report_spec.rb:27` - `summary eq [["Mercado",12550],["Transporte",4000]]` com "Lazer" sem transação | ✅ PASS |
| REP-03 | exclui `transfer` e `income` | nenhuma linha nem valor no total | `spec/models/transaction_spec.rb:111,118` - `Transaction.spending contain_exactly(expense)`; `spec/services/monthly_report_spec.rb:84` - `total_cents eq(5500)`; `spec/requests/reports_spec.rb:32` (Transferência/Receita ausentes das linhas exatas) | ✅ PASS |
| REP-04 | linha "Sem categoria" com o gasto e incluída no total | linha por último, somada; entrada sem categoria abate | `spec/requests/reports_spec.rb:59-63` - `rows eq [["Mercado","R$ 40,00"],["Sem categoria","R$ 500,00"],["Total","R$ 540,00"]]`; `spec/services/monthly_report_spec.rb:52` - `eq [["Mercado",4000],[nil,49000]]`; `spec/models/transaction_spec.rb:104` - `contain_exactly(expense, uncategorized)` | ✅ PASS |
| REP-05 | aviso "1 transação sem categoria" / "<N> transações sem categoria" com link | texto exato + `href=/transactions?uncategorized=1&month=2026-08`; sem transação sem categoria, sem aviso | `spec/requests/reports_spec.rb:71` - `assert_select "a[href=?]", transactions_path(uncategorized: 1, month: "2026-08"), text: "1 transação sem categoria"`; `:79` - idem com `text: "3 transações sem categoria"`; `:87-88` - `body not_to include("sem categoria")` e sem linha | ✅ PASS |
| REP-06 | compra R$ 100,00 + estorno R$ 30,00 → R$ 70,00 | `R$ 70,00` | `spec/requests/reports_spec.rb:47` - `["Mercado", "R$ 70,00"]`; `spec/services/monthly_report_spec.rb:34` - `eq [["Mercado",7000]]` | ✅ PASS |
| REP-07 | total = soma das linhas exibidas | total exato | `spec/requests/reports_spec.rb:35,49,62` - linha `Total` exata; `spec/services/monthly_report_spec.rb:85` - `total_cents eq(report.rows.sum(&:spent_cents))` | ✅ PASS |
| REP-08 | mês sem transação → estado vazio com link `/imports/new` | `data-component=empty-state`, "Nenhuma transação neste mês", link `new_import_path`, sem tabela | `spec/requests/reports_spec.rb:106-110` - `assert_select "[data-component=empty-state]"` com `text: /Nenhuma transação neste mês/`, `a[href=?]` `new_import_path`, `table count: 0`; `spec/services/monthly_report_spec.rb:105,113` - `empty? be(true)` / `be(false)` só com transferência | ✅ PASS |
| REP-09 | clique na categoria → `/transactions?month=aaaa-mm&category_id=<id>` | href exato | `spec/requests/reports_spec.rb:97` - `assert_select "tbody tr:nth-child(1) a[href=?]", transactions_path(month: "2026-08", category_id: groceries.id), text: "Mercado"` | ✅ PASS |
| REP-10 | segmento fora de `aaaa-mm` ou mês fora de 01-12 → 404 | 404 | `spec/requests/reports_spec.rb:114-117` - `%w[2026-13 2026-00 2026-9 abc]` cada um `have_http_status(:not_found)` | ✅ PASS |
| REP-11 | só transações das contas do usuário da sessão | outros usuários (antes e depois) fora | `spec/requests/reports_spec.rb:128` - `rows eq [["Mercado","R$ 40,00"],["Total","R$ 40,00"]]` com transações alheias criadas antes e depois; `spec/services/monthly_report_spec.rb:71` | ✅ PASS |
| REP-22 | clique em "Sem categoria" → `/transactions?uncategorized=1&month=aaaa-mm` | href exato | `spec/requests/reports_spec.rb:98` - `assert_select "tbody tr:nth-child(2) a[href=?]", transactions_path(uncategorized: 1, month: "2026-08"), text: "Sem categoria"` | ✅ PASS |

### P1: Histórico mês × categoria

| Req | Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --------- | -------------------- | ----------------------- | ------ |
| REP-12 | últimos 12 meses com dado, em ordem cronológica | 12 mais recentes, o 13º fora, cronológico | `spec/services/report_history_spec.rb:23` - `months eq((1..12).map { month(n) })` com 2025-12 fora; `spec/requests/reports_spec.rb:157` - `months_in_header eq ["07/2026","08/2026","09/2026"]` | ✅ PASS |
| REP-13 | linhas: categorias `expense` com gasto na janela, "Sem categoria" quando houver, células como no mês | por nome, "Sem categoria" por último, valores exatos, `transfer` fora | `spec/requests/reports_spec.rb:166-171` - `rows eq [["Mercado","","R$ 40,00","-R$ 30,00"],["Transporte","R$ 70,00","",""],["Sem categoria","","R$ 25,00",""],["Total",...]]`; `spec/services/report_history_spec.rb:54,60,67` - `rows eq [groceries, transport, nil]` / `[groceries]` / `[groceries]` | ✅ PASS (⚠️ gap G2 para gasto líquido zero) |
| REP-14 | total por mês = total de `/reports/aaaa-mm` | igualdade por mês | `spec/requests/reports_spec.rb:183` - `expect(history_totals).to eq(monthly_totals)`; `spec/services/report_history_spec.rb:98-100` - `eq [7000, -500, 4000]` e `eq(months.map { MonthlyReport.new(user, m).total_cents })` | ✅ PASS |
| REP-15 | clique na célula → `/transactions?month=...&category_id=<id>` ou `uncategorized=1&month=...` | hrefs exatos | `spec/requests/reports_spec.rb:189-191` - `assert_select "tbody tr:nth-child(1) td a[href=?]", transactions_path(month: "2026-08", category_id: groceries.id), text: "R$ 40,00"` e o de `uncategorized: 1, month: "2026-08"` | ✅ PASS |
| REP-16 | clique no cabeçalho do mês → `/reports/aaaa-mm` | href exato por mês | `spec/requests/reports_spec.rb:158-160` - `assert_select "thead th a[href=?]", report_path(segment)` para 2026-07/08/09 | ✅ PASS |
| REP-17 | sem nenhuma transação → estado vazio com link `/imports/new` | `data-component=empty-state`, "Nenhuma transação importada", link, sem tabela, mesmo com dado de outro usuário | `spec/requests/reports_spec.rb:216-220` - `assert_select "[data-component=empty-state]"` com `text: /Nenhuma transação importada/`, `a[href=?]` `new_import_path`, `table count: 0` | ✅ PASS |
| REP-23 | `nav` com "Relatórios" → `/reports`, `aria-current="page"` em `/reports` e `/reports/aaaa-mm` | link + aria-current nos dois; ausente em outra seção | `spec/requests/reports_spec.rb:227,230,233` - `assert_select "nav a[href=?][aria-current=page]", reports_path, text: "Relatórios"` (e `:not([aria-current])` em `/accounts`) | ✅ PASS |

### P1: Jornada ponta a ponta

| Req | Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --------- | -------------------- | ----------------------- | ------ |
| REP-18 | cadastro → conta "Cartão XP" → importação → categoriza → relatório do mês de vencimento mostra a categoria com o valor | "Educação" `R$ 150,00` em `/reports/2026-09`; sem "Transferência" em 2026-08 | `spec/system/main_journey_spec.rb:32` - `have_css("tbody tr", text: /\AEducação\s+R\$ 150,00\z/)`; `:35` - `have_no_css("tbody tr", text: "Transferência")` | ✅ PASS |

### Edge Cases

| Req | Edge case | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --------- | -------------------- | ----------------------- | ------ |
| REP-19 | categoria só com estorno | `-R$ 30,00`, abatido do total | `spec/requests/reports_spec.rb:48-49` - `["Transporte","-R$ 30,00"]`, `["Total","R$ 40,00"]`; `spec/services/monthly_report_spec.rb:43-44` - `[["Transporte",10000],["Mercado",-3000]]`, `total_cents eq(7000)` | ✅ PASS |
| REP-20 | menos de 12 meses com dado | só os meses existentes | `spec/services/report_history_spec.rb:32` - `months eq [month(6), month(7), month(8)]` (outro usuário em 05 fora); `spec/requests/reports_spec.rb:197` - `months_in_header.size eq(3)` | ✅ PASS |
| REP-21 | categoria muda de `expense` para `transfer` | some em todos os meses na próxima leitura | `spec/models/transaction_spec.rb:125` - `contain_exactly(uncategorized)`; `spec/services/monthly_report_spec.rb:125` - `eq [["Transporte",1000]]`; `spec/services/report_history_spec.rb:76` - `rows eq [transport]` | ✅ PASS |

Assumptions também cobertas: ordem por gasto com empate por nome (`spec/services/monthly_report_spec.rb:61`, ids em ordem inversa à do nome, então discrimina); "Sem categoria" por último mesmo sendo o maior (`spec/services/monthly_report_spec.rb:52`); "mês com dado" inclui mês só com transferência (`spec/services/report_history_spec.rb:41-42`); estorno sem categoria abate (`spec/services/monthly_report_spec.rb:52`).

**Status**: ✅ 23/23 ACs com evidência que bate com o resultado da spec. ⚠️ 2 spec-precision gaps menores (G1, G2), em cenários que a spec não define.

### Spec-precision gaps

- **G1 (REP-01, menor; resolvido por REP-24 no follow-up)**: "o mês mais recente com transação" não diz se inclui mês futuro. Pela AD-002, uma parcela cai no mês de vencimento da fatura, então o usuário pode ter `reference_month` depois do mês corrente. `app/services/monthly_report.rb:12` usa `maximum(:reference_month)`, que devolve o mês futuro. Os testes (`spec/services/monthly_report_spec.rb:139`, `spec/requests/root_spec.rb:26`) só usam meses passados. O comportamento é plausível, mas não está na spec nem tem teste.
- **G2 (REP-13, menor; resolvido por REP-25 no follow-up)**: o mês diz "categoria `expense` com transações" (REP-02) e o histórico diz "com gasto em algum desses meses" (REP-13). Uma categoria cujo gasto líquido na janela é zero (compra e estorno iguais) aparece no histórico com `R$ 0,00`, porque `app/services/report_history.rb:27` usa as chaves do `group`, não o valor. A spec não diz se "com gasto" significa "com transação" ou "gasto ≠ 0", e nenhum teste fixa isso.

---

## Discrimination Sensor

Worktree descartável em `c419fc6` no scratchpad, testes rodados com `docker compose run --rm -v <worktree>:/app web bundle exec rspec spec/models/transaction_spec.rb spec/services/monthly_report_spec.rb spec/services/report_history_spec.rb spec/requests/reports_spec.rb spec/requests/root_spec.rb` (64 exemplos). M23 roda `spec/system`. Cada mutação foi revertida com `git checkout -- .` antes da seguinte.

| Mutation | File:line | Description | Killed? |
| -------- | --------- | ----------- | ------- |
| M1 | `app/models/transaction.rb:12` | `spending` inclui `transfer` (`kind: %w[expense transfer]`) | ✅ Killed (12 falhas) |
| M2 | `app/models/transaction.rb:12` | `spending` inclui `income` (`where.not(kind: "transfer")`) | ✅ Killed (3) |
| M3 | `app/services/monthly_report.rb:35` | remove a negação da soma | ✅ Killed (14) |
| M4 | `app/services/monthly_report.rb:22` | "Sem categoria" primeiro | ✅ Killed (3) |
| M5 | `app/services/monthly_report.rb:42` | gasto em ordem crescente | ✅ Killed (5) |
| M6 | `app/services/monthly_report.rb:40` | desempate por `id` em vez de `name` | ✅ Killed (1) |
| M7 | `app/services/monthly_report.rb:9` | `initial_month_for` devolve o máximo mesmo com dado no mês corrente | ✅ Killed (1) |
| M8 | `app/services/monthly_report.rb:32` | `Transaction` sem o dono (`@user.transactions` → `Transaction`) | ✅ Killed (4) |
| M9 | `app/services/monthly_report.rb:29` | `empty?` usa `spending` (mês só com transferência vira vazio) | ✅ Killed (1) |
| M10 | `app/services/report_history.rb:2` | janela de 13 meses | ✅ Killed (2) |
| M11 | `app/services/report_history.rb:9` | tira o `.reverse` (ordem decrescente) | ✅ Killed (7) |
| M12 | `app/services/report_history.rb:14` | "Sem categoria" primeiro no histórico | ✅ Killed (3) |
| M13 | `app/services/report_history.rb:24` | remove a negação no histórico | ✅ Killed (5) |
| M14 | `app/services/report_history.rb:9` | `months` sem o dono | ✅ Killed (3) |
| M15 | `app/services/report_history.rb:23` | células sem o filtro `spending` | ✅ Killed (7) |
| M16 | `config/routes.rb:11` | restrição afrouxada para `/\d{4}-\d{1,2}/` | ✅ Killed (1) |
| M17 | `config/locales/pt-BR.yml` (`reports.uncategorized_warning.other`) | plural no singular ("transação") | ✅ Killed (1) |
| M18 | `app/helpers/application_helper.rb:29` | link de "Sem categoria" sem `uncategorized=1` | ✅ Killed (2) |
| M19 | `app/views/reports/show.html.erb:13` | link do aviso sem `month` | ✅ Killed (2) |
| M20 | `app/helpers/application_helper.rb:27` | link de categoria sem `month` | ✅ Killed (2) |
| M21 | `app/views/layouts/application.html.erb:32` | "Relatórios" com `section: :transactions` (sem `aria-current`) | ✅ Killed (1) |
| M22 | `app/services/monthly_report.rb:25` | total do mês sem a linha "Sem categoria" | ✅ Killed (4) |
| M23 | `app/services/monthly_report.rb:35` | remove a negação, contra `spec/system` só | ✅ Killed (achou `"Educação\t-R$ 150,00"`) |

**Sensor depth**: expandido (≥5 mutações; 23 cobrindo todos os ramos novos de scope, services, rota, helper, locale, view e layout)
**Sensor verdict**: 23/23 killed - PASS
**Isolation**: `git status --porcelain` do tree real vazio antes e depois; worktree removido com `git worktree remove --force` e `git worktree prune`.

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ Dois services curtos, um scope, dois controllers de uma ação |
| Surgical changes | ✅ Só arquivos da feature; `root` provisório trocado como a spec pede |
| No scope creep | ✅ Sem gráfico, orçamento ou exportação |
| Matches patterns | ✅ `table_tag`, `empty_state_tag`, `link_button_tag`, `nav_link_tag`, `money`; CRUD (`LatestReportsController#show` em vez de ação customizada) |
| Spec-anchored outcome check (asserted values match spec) | ✅ Textos, valores, hrefs e status exatos |
| Per-layer Coverage Expectation met (domain 1:1 ACs; routes happy+edge+error) | ✅ `/`, `/reports`, `/reports/:month`: caminho feliz, vazio, 404 e sem sessão |
| Every test maps to a spec requirement - no unclaimed tests | ✅ O teste "Tudo categorizado" (`spec/requests/root_spec.rb:47`) mapeia para o Done-when de T5 (CATZ-02) |
| Documented guidelines followed: `~/.claude/rules/principles.md`, `~/.claude/rules/cli.md`, skill `rails-dev` com exceções da memória, `.specs/STATE.md` (AD-002, AD-005, AD-009, AD-011) | ✅ |

Observação sem bloqueio: o formato `aaaa-mm` está em dois lugares, a restrição de `config/routes.rb:11` e a regex de `Transaction.month_from_param` (`app/models/transaction.rb:23`, da slice categorization). Com a restrição, `month_from_param` nunca devolve `nil` em `ReportsController#show`.

---

## Edge Cases

- [x] Categoria só com estorno → `-R$ 30,00`, abatido do total (REP-19)
- [x] Menos de 12 meses → só os meses existentes (REP-20)
- [x] Categoria muda de `expense` para `transfer` → some na próxima leitura (REP-21)

---

## Fix Plans

Nenhum bloqueante. Sugestões para os gaps de precisão (decisão do dono da spec):

- **G1**: registrar na tabela de Assumptions se o mês inicial de `GET /` pode ser um mês futuro (parcela) e acrescentar um exemplo em `spec/services/monthly_report_spec.rb` com `reference_month` depois de `today` e nada no mês corrente.
- **G2**: registrar se "com gasto" em REP-13 significa "com transação" (comportamento atual) ou "gasto ≠ 0", e fixar com um exemplo de compra e estorno iguais em `spec/services/report_history_spec.rb`.

---

## Requirement Traceability Update

| Requirement | Previous Status | New Status |
| ----------- | --------------- | ---------- |
| REP-01..REP-23 | Pending | ✅ Verified |

(O Verifier não edita `spec.md`; a atualização fica para o orquestrador.)

---

## Summary

**Overall**: ✅ Ready

**Spec-anchored check**: 23/23 ACs batem com a spec na rodada 0; 2 spec-precision gaps menores (G1, G2), resolvidos no follow-up por REP-24 e REP-25
**Sensor**: 23/23 mutações mortas (rodada 0)
**Gate**: 339 passed, 0 failed, 0 skipped em `c419fc6` (+51 desde `a28184e`)

**Estado atual (REP-01..REP-25, em `17aa4fa`)**: ✅ Ready. 25/25 com evidência, gate 344/0, sensor do follow-up 8/8.

---

## Follow-up: REP-24 / REP-25

**Verdict**: PASS
**Date**: 2026-09-26
**Diff range**: `bf09faf..17aa4fa`. São 2 commits: `aa5ee45` (teste e spec de REP-24) e `17aa4fa` (REP-25). Eles mexem em 7 arquivos, com +69 e −5 linhas: `app/services/monthly_report.rb`, `app/services/report_history.rb`, `.specs/features/reports/spec.md`, `spec/requests/reports_spec.rb`, `spec/requests/root_spec.rb`, `spec/services/monthly_report_spec.rb` e `spec/services/report_history_spec.rb`. `bf09faf` só mexe em `.specs/STATE.md`.
**Verifier**: sub-agente independente (autor ≠ verificador), evidence-or-zero

### Gate Check

- **Gate command**: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"`, rodado no tree real em `17aa4fa`
- **Exit code**: 0
- **RuboCop**: `122 files inspected, no offenses detected`
- **Brakeman**: `Security Warnings: 0`, "No warnings found"
- **RSpec**: `344 examples, 0 failures`, 0 pending, com o system spec incluído
- **Test count**: 339 em `bf09faf` (igual a `c419fc6`, porque o delta entre eles é só docs) → 344 em `17aa4fa`. **Delta**: +5, todos novos. O diff só acrescenta linhas de teste; nenhum `it` foi removido e nenhuma asserção existente mudou.
- **Regressão REP-01..REP-23**: todos os exemplos citados nas tabelas da rodada 0 continuam passando. Os números de linha dessas tabelas se referem a `c419fc6`; em `17aa4fa` os exemplos de `spec/requests/reports_spec.rb` depois da linha 63, de `spec/requests/root_spec.rb` depois da 35 e de `spec/services/*_spec.rb` depois do bloco novo estão deslocados em +10 a +15 linhas. O conteúdo não mudou.

### Spec-Anchored Acceptance Criteria

| Req | Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --------- | -------------------- | ----------------------- | ------ |
| REP-24 | WHILE o mês corrente não tem transação, WHEN o mês mais recente com transação é posterior ao corrente THEN `GET /` redireciona (302) para esse mês | 302 para `/reports/2026-11`, com hoje = 2026-09-26, dado em 2026-08 e 2026-11 e nada em 2026-09 | `spec/requests/root_spec.rb:38-45` - `expect(response).to have_http_status(:found)` + `expect(response).to redirect_to("/reports/2026-11")`. O `travel_to(Date.new(2026, 9, 26))` do `around` (`:14`) fixa o mês corrente. A implementação é `app/services/monthly_report.rb:12` (`maximum(:reference_month)`), sem mudança de código. | ✅ PASS |
| REP-25 (mês, categoria) | gasto líquido zero de uma categoria no mês → linha omitida em `/reports/aaaa-mm` | Mercado (−40 +40) some; só Transporte `R$ 10,00` e Total `R$ 10,00` | `spec/requests/reports_spec.rb:66-73` - `expect(rows).to eq([ [ "Transporte", "R$ 10,00" ], [ "Total", "R$ 10,00" ] ])`; `spec/services/monthly_report_spec.rb:55-65` - `expect(summary(report)).to eq([ [ "Transporte", 1000 ] ])` e `expect(report.total_cents).to eq(1000)` | ✅ PASS |
| REP-25 (mês, "Sem categoria") | gasto líquido zero de "Sem categoria" → linha omitida, mas o aviso continua contando as transações | sem linha `nil`; `uncategorized_count` = 2 | `spec/services/monthly_report_spec.rb:55-66` - `summary(report) eq([ [ "Transporte", 1000 ] ])` (sem `nil`) e `expect(report.uncategorized_count).to eq(2)`. O aviso da view usa `@report.uncategorized_count.positive?` (`app/views/reports/show.html.erb:10`), que não depende das linhas. | ✅ PASS |
| REP-25 (histórico, zero em todos os meses) | linha omitida em `/reports` quando o gasto líquido é zero em todos os meses da janela | Mercado (zero em 08) e "Sem categoria" (zero em 09) somem; na página, "Lazer" (zero em 08) some | `spec/services/report_history_spec.rb:70-81` - `expect(history.rows).to eq([ transport ])` e `expect(history.months).to eq([ month(8), month(9) ])` (os meses continuam, porque "mês com dado" não depende do gasto); `spec/requests/reports_spec.rb:204-211` - `expect(rows.map(&:first)).to eq([ "Mercado", "Transporte", "Sem categoria", "Total" ])` | ✅ PASS |
| REP-25 (histórico, não zero em algum mês) | linha que não é zero em algum mês fica, mesmo que some zero na janela | Transporte (+100 em 08, −100 em 09) fica; célula de 09 = −100 | `spec/services/report_history_spec.rb:79-80` - `history.rows eq([ transport ])` e `expect(history.cell_cents(transport, month(9))).to eq(-100)` | ✅ PASS |

**Status**: ✅ 2/2 exigências novas (5 facetas) com evidência que bate com o resultado da spec. Nenhum spec-precision gap novo.

### Discrimination Sensor

Worktree descartável (`git worktree add --detach`) em `17aa4fa` no scratchpad. Os testes rodaram com `docker compose run --rm -v <worktree>:/app web bundle exec rspec spec/services/monthly_report_spec.rb spec/services/report_history_spec.rb spec/requests/reports_spec.rb spec/requests/root_spec.rb` (52 exemplos). Cada mutação foi revertida com `git checkout -- .` antes da seguinte.

| Mutation | File:line | Description | Killed? |
| -------- | --------- | ----------- | ------- |
| F1 | `app/services/monthly_report.rb:36` | remove o `.reject { \|_, cents\| cents.zero? }` | ✅ Killed (2: `monthly_report_spec.rb:55`, `reports_spec.rb:66`) |
| F2 | `app/services/monthly_report.rb:36` | rejeita zero só na linha "Sem categoria" (categorias zeradas ficam) | ✅ Killed (2: `monthly_report_spec.rb:55`, `reports_spec.rb:66`) |
| F3 | `app/services/monthly_report.rb:36` | rejeita zero só nas categorias ("Sem categoria" zerada fica) | ✅ Killed (1: `monthly_report_spec.rb:55`) |
| F4 | `app/services/report_history.rb:27` | rejeita a linha pela soma da janela em vez de "zero em todos os meses" | ✅ Killed (1: `report_history_spec.rb:70`) |
| F5 | `app/services/report_history.rb:27` | remove o `reject` do histórico | ✅ Killed (2: `report_history_spec.rb:70`, `reports_spec.rb:204`) |
| F6 | `app/services/report_history.rb:27` | rejeita zero só nas categorias ("Sem categoria" zerada fica no histórico) | ✅ Killed (1: `report_history_spec.rb:70`) |
| F7 | `app/services/monthly_report.rb:12` | `initial_month_for` limitado ao mês corrente (`[max, current].min`) | ✅ Killed (1: `root_spec.rb:38`) |
| F8 | `app/services/monthly_report.rb:27` | `uncategorized_count` vira 0 quando a linha "Sem categoria" some (aviso deixaria de contar) | ✅ Killed (1: `monthly_report_spec.rb:55`) |

**Sensor depth**: expandido (8 mutações, cobrindo os dois lados de cada `reject` novo, a regra "todos os meses" contra "soma da janela", o mês futuro e o aviso)
**Sensor verdict**: 8/8 killed - PASS
**Isolation**: `git status --porcelain` do tree real vazio antes e depois; worktree removido com `git worktree remove --force` e `git worktree prune`; `git worktree list` mostra só o tree real.

### Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ Um `reject` em cada service; REP-24 sem mudança de código |
| Surgical changes | ✅ Só os dois services, a spec e os specs |
| No scope creep | ✅ |
| Matches patterns | ✅ Mesmo estilo dos services (`transform_values`, endless method) |
| Spec-anchored outcome check | ✅ Linhas exatas, totais exatos, status e path exatos |
| Per-layer Coverage Expectation met | ✅ Service e request para REP-25 nos dois relatórios; request para REP-24 |
| Every test maps to a spec requirement | ✅ Os 5 exemplos novos mapeiam para REP-24 ou REP-25 |
| Documented guidelines followed: `~/.claude/rules/principles.md`, skill `rails-dev` com exceções da memória | ✅ |

### Edge Cases

- [x] Mês inicial posterior ao corrente → 302 para ele (REP-24)
- [x] Categoria ou "Sem categoria" com gasto líquido zero no mês → linha omitida, aviso mantém a contagem (REP-25)
- [x] Linha zerada em todos os meses do histórico → omitida; linha que zera só na soma da janela → mantida (REP-25)

### Observações sem bloqueio

- **O1**: o aviso de "Sem categoria" com a linha omitida só é verificado no service (`spec/services/monthly_report_spec.rb:66`). Não há request spec que mostre o aviso na página sem a linha. A view (`app/views/reports/show.html.erb:10`) lê `uncategorized_count` direto, e F8 foi morta, então o risco é baixo.
- **O2**: uma linha mantida no histórico mostra `R$ 0,00` (com link) no mês em que zera, porque `app/views/reports/index.html.erb:16` só esconde célula `nil`. A spec não define essa célula, e o comportamento é o mesmo de antes do follow-up. Não é gap de REP-25.

### Requirement Traceability Update

| Requirement | Previous Status | New Status |
| ----------- | --------------- | ---------- |
| REP-24 | Verified (marcado pelo autor) | ✅ Verified (independente) |
| REP-25 | Verified (marcado pelo autor) | ✅ Verified (independente) |
| REP-01..REP-23 | ✅ Verified | ✅ Verified (sem regressão, gate 344/0) |

### Summary

**Overall**: ✅ Ready
**Spec-anchored check**: 2/2 exigências novas batem com a spec; nenhum spec-precision gap
**Sensor**: 8/8 mutações mortas
**Gate**: 344 passed, 0 failed, 0 skipped (+5 desde `bf09faf`)
