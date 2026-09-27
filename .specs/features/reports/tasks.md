# Reports Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/reports/spec.md`
**Design**: não há arquivo próprio. É leitura pura sobre `transactions` e `categories`, sem tabela nova. As decisões abaixo ficam nas tarefas.
**Status**: In Progress

### Decisões desta slice

- **O que entra no gasto.** Scope `Transaction.spending`: transações sem categoria ou de categoria `expense` (REP-03, REP-04). É a única definição do que conta como gasto; o relatório do mês e o histórico usam a mesma. Como o `kind` é lido na consulta, mudar uma categoria para `transfer` a tira de todos os meses na próxima leitura (REP-21).
- **Relatório do mês** é o service `MonthlyReport.new(user, month)`:
  - `rows`: lista de `Row(category, spent_cents)`, com `category` `nil` para "Sem categoria". Ordem: gasto decrescente, empate por nome; "Sem categoria" sempre por último.
  - `spent_cents` = −(soma de `amount_cents`).
  - Expõe também `total_cents` (soma das linhas), `uncategorized_count` e `empty?` (o mês não tem nenhuma transação do usuário, de qualquer categoria).
  - `MonthlyReport.initial_month_for(user, today: Date.current)` aplica a regra de mês inicial de `GET /`.
- **Histórico** é o service `ReportHistory.new(user)`:
  - `months`: os últimos 12 `reference_month` com qualquer transação do usuário, em ordem cronológica.
  - `rows`: categorias `expense` com gasto em algum desses meses, por nome, e "Sem categoria" por último quando houver.
  - `cell_cents(category, month)` e `total_cents(month)`. Células usam o mesmo `spending`, então o total de cada coluna bate com `MonthlyReport` (REP-14).
- **Rotas.**
  - `root "latest_reports#show"` redireciona com 302 para o mês inicial (REP-01). É um controller próprio porque a skill `rails-dev` não aceita ação fora das sete do CRUD.
  - `get "reports" => "reports#index"` mostra o histórico.
  - `get "reports/:month" => "reports#show"`, com a restrição `month: /\d{4}-(0[1-9]|1[0-2])/`. Um segmento fora do formato não casa com a rota e responde 404 (REP-10).
- **Links.**
  - Uma categoria linka para `/transactions?month=aaaa-mm&category_id=<id>`.
  - "Sem categoria", no mês e no histórico, linka para `/transactions?uncategorized=1&month=aaaa-mm`.
  - O filtro já existe na slice categorization.
- **Navegação.** "Relatórios" entra no `nav`, apontando para `/reports`, com `section: :reports`.
- **Jornada e2e (AD-011, registrada no T7).** RSpec system spec com `capybara-playwright-driver` (Chromium headless), em `spec/system`. Roda dentro do container `web`, com o banco de teste e a limpeza transacional das outras specs. O importador roda via `perform_enqueued_jobs`, e o fixture é a fatura XP anonimizada de `spec/fixtures/files/xp_card.pdf`. Isso segue a matriz da slice authentication. O `npx playwright test` da spec vira `docker compose run --rm web bundle exec rspec spec/system`.
- **Ajustes na spec.** Cada um é feito na tarefa indicada, pelas lições L-009, L-010 e L-024.
  - Aviso de REP-05 no singular e no plural: "1 transação sem categoria" e "<N> transações sem categoria". Textos em `pt-BR.yml` com `count` (T4).
  - Empate de gasto no mês é desempatado por nome. Ordem por nome, no mês e no histórico, é a de `order(:name)` no PostgreSQL, com a collation do banco e igual a `/categories` (T2).
  - Novo REP-22: no mês, a linha "Sem categoria" linka para `/transactions?uncategorized=1&month=aaaa-mm` (T4).
  - Novo REP-23: o `nav` mostra "Relatórios" apontando para `/reports` (T6).
  - O Independent Test da jornada passa a ser `docker compose run --rm web bundle exec rspec spec/system` (T7).

---

## Test Coverage Matrix

> Gerado a partir do código, das guidelines e da spec; confirmar antes do Execute.
>
> Guidelines encontradas:
> - `~/.claude/rules/cli.md` e `~/.claude/rules/principles.md`.
> - skill `rails-dev`, com as exceções da memória: RSpec + FactoryBot, bigint + FK e services.
> - `.specs/STATE.md`, decisões AD-005, AD-007, AD-009 e AD-010.
> - `.design/controle-de-gastos.md`: Playwright só no caminho feliz.
>
> Lições confirmadas aplicadas:
> - L-005: status exato de todo redirect.
> - L-007: cada ramo de falha tem um AC.
> - L-008: dono testado com outros usuários antes e depois.
> - L-009: textos exatos.
> - L-010: ordem por texto com collation declarada.
> - L-017: valor negativo com formato declarado.
>
> Lições candidatas usadas como checklist:
> - L-004: efeito negativo com outros registros presentes.
> - L-011: marcador de componente (`data-component="empty-state"`).
> - L-012: ramos de helper sem rota.
> - L-015: todos os ramos de condicional de view.
> - L-019: fronteira de data exata (12º e 13º mês).
> - L-021: cada cláusula de AC composto.
>
> Piso: os specs de categorization e imports.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Model (scope) | unit | Todo ramo do scope; 1:1 com os ACs de modelo; edge cases | `spec/models/**/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/models` |
| Service (relatório do mês, histórico) | unit | Todos os ramos (ordem, sinal, "Sem categoria", vazio, mês inicial, janela de 12 meses, dono); 1:1 com os ACs; edge cases | `spec/services/**/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/services` |
| Controller / rota / view | integration (request spec) | Toda rota: caminho feliz, edge cases e erros (404 de mês inválido, redirect sem sessão); textos, links e status exatos da spec | `spec/requests/**/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/requests` |
| Jornada ponta a ponta | e2e (system spec com Playwright) | Só a jornada REP-18 | `spec/system/**/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/system` |

## Gate Check Commands

> Gerado a partir de `~/.claude/rules/cli.md` e AD-009; confirmar antes do Execute.

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | After tasks with unit tests only | `docker compose run --rm web bundle exec rspec spec/models spec/services spec/jobs spec/helpers` |
| Full | After tasks with integration/e2e tests | `docker compose run --rm web bundle exec rspec` |
| Build | After phase completion or config-only tasks | `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"` |

---

## Execution Plan

Phases are ordered and run sequentially - each phase completes before the next begins, and tasks within a phase execute in order.

### Phase 1: Domínio

```
T1 → T2 → T3
```

### Phase 2: Telas

```
T4 → T5 → T6
```

### Phase 3: Jornada

```
T7
```

---

## Task Breakdown

### T1: Scope `Transaction.spending`

**What**: Scope `spending` no `Transaction`: `left_joins(:category)` e depois transações sem categoria ou de categoria `expense`.
**Where**: `app/models/transaction.rb` (modify)
**Depends on**: None
**Reuses**: scopes da slice categorization; `Category#kind`
**Requirement**: REP-03, REP-04, REP-21

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Model spec: inclui transação de categoria `expense` e transação sem categoria (REP-04)
- [x] Model spec: exclui transação de categoria `transfer` e de categoria `income`, cada uma num exemplo (REP-03)
- [x] Model spec: categoria `expense` que muda para `transfer` deixa de aparecer na próxima consulta (REP-21)
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/models spec/services spec/jobs spec/helpers`
- [x] Test count: 4+ exemplos novos, nenhum removido

**Tests**: unit
**Gate**: quick

**Commit**: `feat(reports): scope spending transactions`

---

### T2: Service `MonthlyReport`

**What**: `MonthlyReport.new(user, month)`:
- `rows`, `total_cents`, `uncategorized_count` e `empty?`, como em "Decisões desta slice".
- `MonthlyReport.initial_month_for(user, today: Date.current)`: o mês corrente se tiver transação; senão, o `reference_month` mais recente com transação; se o usuário não tiver nenhuma, o mês corrente.
- Nesta tarefa, a spec ganha o ajuste de ordem: empate por nome e collation do banco.

**Where**: `app/services/monthly_report.rb`
**Depends on**: T1
**Reuses**: `Transaction.spending`, `Transaction.in_reference_month`, `User#transactions`
**Requirement**: REP-01, REP-02, REP-04, REP-06, REP-07, REP-08, REP-11, REP-19, REP-21

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Service spec: uma linha por categoria `expense` com transação no mês, e `spent_cents` = −(soma). Categoria `expense` sem transação no mês não aparece (REP-02)
- [x] Service spec: compra de −10000 e estorno de +3000 na mesma categoria → 7000 (REP-06)
- [x] Service spec: só estorno de +3000 → −3000, abatido do total (REP-19)
- [x] Service spec: linha "Sem categoria" (`category` `nil`) com o gasto das transações sem categoria. Uma entrada sem categoria abate. A linha fica por último mesmo com o maior gasto, e `uncategorized_count` conta essas transações (REP-04)
- [x] Service spec: linhas em gasto decrescente, com empate desempatado por nome
- [x] Service spec: `total_cents` = soma das linhas, e transações `transfer` e `income` do mês ficam fora (REP-07)
- [x] Service spec: transações de outro mês ficam fora; transações de outros usuários (criados antes e depois) ficam fora do mesmo mês (REP-11, L-008)
- [x] Service spec: `empty?` é verdadeiro sem nenhuma transação no mês e falso quando o mês só tem transferência (REP-08)
- [x] Service spec: `initial_month_for` cobre os três ramos (mês corrente com dado; mais recente com dado, ignorando outro usuário; nenhum dado) (REP-01)
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/models spec/services spec/jobs spec/helpers`
- [x] Test count: 11+ exemplos novos, nenhum removido

**Tests**: unit
**Gate**: quick

**Commit**: `feat(reports): compute monthly spending by category`

---

### T3: Service `ReportHistory`

**What**: `ReportHistory.new(user)`: `months`, `rows`, `cell_cents(category, month)` e `total_cents(month)`, como em "Decisões desta slice". Célula sem gasto devolve `nil`, e a view mostra vazio.
**Where**: `app/services/report_history.rb`
**Depends on**: T2
**Reuses**: `Transaction.spending`. As linhas são as próprias categorias, com `nil` para "Sem categoria"; o `Row` de `MonthlyReport` não serve, porque o histórico não tem um gasto único por linha
**Requirement**: REP-12, REP-13, REP-14, REP-20, REP-21

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Service spec: com dado em 13 meses, `months` traz os 12 mais recentes em ordem cronológica e deixa o mais antigo fora (REP-12, L-019)
- [x] Service spec: com dado em 3 meses, `months` traz só os 3 (REP-20)
- [x] Service spec: mês só com transferência conta como mês com dado (Assumption "Mês com dado")
- [x] Service spec: `rows` traz as categorias `expense` com gasto em algum mês da janela, por nome, e "Sem categoria" por último só quando houver. Categoria com gasto só fora da janela não aparece (REP-13)
- [x] Service spec: `cell_cents` segue o sinal de REP-06 e REP-19, e `total_cents(month)` é igual a `MonthlyReport.new(user, month).total_cents` em cada mês de um cenário com 3 meses (REP-14)
- [x] Service spec: categoria que muda para `transfer` some das linhas (REP-21); transações de outros usuários ficam fora (L-008)
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/models spec/services spec/jobs spec/helpers`
- [x] Test count: 7+ exemplos novos, nenhum removido

**Tests**: unit
**Gate**: build

**Commit**: `feat(reports): build month by category history`

---

### T4: Relatório do mês `/reports/aaaa-mm`

**What**:
- Rota `reports/:month` com restrição de formato; `ReportsController#show` e a view `reports/show.html.erb`.
- A tabela usa `table_tag`, com as colunas "Categoria" e "Gasto" e o total do mês. Os valores usam `money`.
- Aviso de "sem categoria" com link. Os textos ficam em `pt-BR.yml` com `count`.
- Estado vazio via `empty_state_tag "Nenhuma transação neste mês"`, com `link_button_tag "Importar arquivo", new_import_path`.
- Nesta tarefa, a spec ganha o texto do aviso no singular e REP-22.

**Where**: `app/controllers/reports_controller.rb`
**Depends on**: None (Phase 1 completa)
**Reuses**: `MonthlyReport`, `table_tag`, `empty_state_tag`, `link_button_tag`, `money`
**Requirement**: REP-02, REP-03, REP-04, REP-05, REP-06, REP-07, REP-08, REP-09, REP-10, REP-11, REP-19, REP-22

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Request spec: linhas com nome e valor exatos (`R$ 1.234,56`) e total exato. Categorias `transfer` e `income` do mês não aparecem nem entram no total (REP-02, REP-03, REP-07)
- [x] Request spec: compra de R$ 100,00 e estorno de R$ 30,00 → `R$ 70,00`; categoria só com estorno → `-R$ 30,00` (REP-06, REP-19)
- [x] Request spec: linha "Sem categoria" por último e somada no total (REP-04)
- [x] Request spec: aviso "1 transação sem categoria" e "3 transações sem categoria", cada um com link para `/transactions?uncategorized=1&month=aaaa-mm`. Sem transação sem categoria, nem aviso nem linha (REP-05, L-015)
- [x] Request spec: linha de categoria linka para `/transactions?month=aaaa-mm&category_id=<id>` (REP-09); a linha "Sem categoria" linka para `/transactions?uncategorized=1&month=aaaa-mm` (REP-22)
- [x] Request spec: mês sem transação mostra `data-component="empty-state"` com o texto e o link para `/imports/new` (REP-08, L-011)
- [x] Request spec: `/reports/2026-13`, `/reports/2026-00`, `/reports/2026-9` e `/reports/abc` → 404 (REP-10)
- [x] Request spec: transações de outro usuário no mesmo mês não aparecem (REP-11); sem sessão, redireciona para `/session/new`
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec`
- [x] Test count: 12+ exemplos novos, nenhum removido

**Tests**: integration
**Gate**: full

**Commit**: `feat(reports): show monthly spending report`

---

### T5: `GET /` abre o relatório

**What**: `root "latest_reports#show"`, no lugar do `redirect("/accounts")` provisório. `LatestReportsController#show` redireciona com 302 para `report_path(month_param(MonthlyReport.initial_month_for(Current.user)))`. `spec/requests/root_spec.rb` é reescrito para o novo comportamento.
**Where**: `config/routes.rb` (modify)
**Depends on**: T4
**Reuses**: `MonthlyReport.initial_month_for`
**Requirement**: REP-01

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Request spec: com transação no mês corrente, `GET /` → 302 para `/reports/<mês corrente>` (REP-01)
- [x] Request spec: sem transação no mês corrente, → 302 para o mês mais recente com dado do usuário. Outro usuário com dado mais recente não interfere (REP-01, L-008)
- [x] Request spec: sem nenhuma transação, → 302 para `/reports/<mês corrente>` (REP-01)
- [x] Request spec: sem sessão, `GET /` redireciona para `/session/new`
- [x] Request spec: o link "Ver relatório" do estado "Tudo categorizado" chega ao relatório (CATZ-02, seguindo o redirect)
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec`
- [x] Test count: 5+ exemplos, com os exemplos antigos de `root_spec.rb` substituídos pelo novo comportamento

**Tests**: integration
**Gate**: full

**Commit**: `feat(reports): open the report from the root path`

---

### T6: Histórico `/reports`

**What**:
- Rota `reports`; `ReportsController#index` e a view `reports/index.html.erb`.
- Tabela com linhas de categoria, colunas de mês e uma linha "Total". O cabeçalho de mês mostra `mm/aaaa` e linka para `/reports/aaaa-mm`; as células linkam para `/transactions`.
- Estado vazio via `empty_state_tag "Nenhuma transação importada"`, com o link "Importar arquivo".
- "Relatórios" entra no `nav`.
- Nesta tarefa, a spec ganha REP-23.

**Where**: `app/views/reports/index.html.erb`
**Depends on**: T5
**Reuses**: `ReportHistory`, `table_tag`, `empty_state_tag`, `nav_link_tag`, `money`
**Requirement**: REP-12, REP-13, REP-14, REP-15, REP-16, REP-17, REP-20, REP-23

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Request spec: cabeçalhos de mês em ordem cronológica, cada um linkando para `/reports/aaaa-mm` (REP-12, REP-16)
- [x] Request spec: linhas por nome e "Sem categoria" por último, com valores exatos por célula. Categoria `transfer` não aparece (REP-13)
- [x] Request spec: com 3 meses, o total de cada coluna é igual ao total mostrado em `/reports/aaaa-mm` daquele mês (REP-14)
- [x] Request spec: célula de categoria linka para `/transactions?month=aaaa-mm&category_id=<id>`, e célula "Sem categoria" para `/transactions?uncategorized=1&month=aaaa-mm` (REP-15)
- [x] Request spec: com 2 meses de dado, só 2 colunas (REP-20)
- [x] Request spec: usuário sem transação vê `data-component="empty-state"` com o link para `/imports/new` (REP-17); com transação só de outro usuário, também (L-008)
- [x] Request spec: o `nav` tem "Relatórios" apontando para `/reports`, com `aria-current="page"` em `/reports` e `/reports/aaaa-mm` (REP-23)
- [x] Gate check passes: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"`
- [x] Test count: 8+ exemplos novos, nenhum removido

**Tests**: integration
**Gate**: build

**Commit**: `feat(reports): show month by category history`

---

### T7: Jornada ponta a ponta com Playwright

**What**:
- Infraestrutura:
  - `capybara` e `capybara-playwright-driver` no grupo `test` do `Gemfile`.
  - Node e o Chromium do Playwright, com as dependências de sistema, no `Dockerfile.dev`.
  - `spec/support/system.rb` com `driven_by :playwright` headless.
- `spec/system/main_journey_spec.rb` com a jornada:
  - cadastro;
  - conta "Cartão XP" (`xp_card`);
  - importação de `spec/fixtures/files/xp_card.pdf` com `perform_enqueued_jobs`;
  - na fila "Sem categoria", a parcela "CURSO EXEMPLO - Parcela 2/5" (R$ 150,00) categorizada como "Educação". Só parcela cai no mês de vencimento (AD-002); "SUPERMERCADO EXEMPLO", de 03/08, cai em 2026-08;
  - abertura de `/reports/2026-09`, mês do vencimento 09/09/2026, e de `/reports/2026-08`, onde fica o pagamento de fatura.
- AD-011 registrada em `.specs/STATE.md`, e o Independent Test da jornada atualizado na spec.

**Where**: `spec/system/main_journey_spec.rb`
**Depends on**: None (Phase 2 completa)
**Reuses**: `spec/fixtures/files/xp_card.pdf`; telas das slices anteriores; `DefaultCategories`
**Requirement**: REP-18

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] System spec: depois da jornada, `/reports/2026-09` mostra "Educação" com `R$ 150,00`, e `/reports/2026-08`, mês do pagamento de fatura, não mostra linha "Transferência" (REP-18)
- [x] O Chromium roda headless dentro do container `web` sem passo manual depois de `docker compose build web`
- [x] Gate check passes: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"`
- [x] Test count: 1 system spec novo, nenhum removido

**Tests**: e2e
**Gate**: build

**Commit**: `test(reports): cover the main journey in a browser`

---

## Phase Execution Map

```
Phase 1 → Phase 2 → Phase 3

Phase 1:  T1 → T2 → T3
Phase 2:  T4 → T5 → T6
Phase 3:  T7
```

São 7 tarefas, que cabem num lote só, então a execução é inline, sem subagentes. Depois do T7, roda o Verifier.

---

## Task Granularity Check

| Task | Scope | Status |
| ---- | ----- | ------ |
| T1: scope `spending` | 1 scope | ✅ Granular |
| T2: relatório do mês | 1 service | ✅ Granular |
| T3: histórico | 1 service | ✅ Granular |
| T4: página do mês | 1 ação + view + rota + locale | ⚠️ Mesmo padrão das páginas anteriores |
| T5: `GET /` | 1 rota + 1 ação | ✅ Granular |
| T6: histórico | 1 ação + view + rota + link no `nav` | ⚠️ Mesmo padrão do T4 de categorization |
| T7: jornada | infraestrutura e2e + 1 system spec | ⚠️ A infraestrutura só se prova rodando a jornada; separar deixaria uma tarefa sem teste |

## Diagram-Definition Cross-Check

| Task | Depends On (task body) | Diagram Shows | Status |
| ---- | ---------------------- | ------------- | ------ |
| T1 | None | início da Phase 1 | ✅ Match |
| T2 | T1 | T1 → T2 | ✅ Match |
| T3 | T2 | T2 → T3 | ✅ Match |
| T4 | None (Phase 1 completa) | início da Phase 2 | ✅ Match |
| T5 | T4 | T4 → T5 | ✅ Match |
| T6 | T5 | T5 → T6 | ✅ Match |
| T7 | None (Phase 2 completa) | início da Phase 3 | ✅ Match |

## Test Co-location Validation

| Task | Code Layer Created/Modified | Matrix Requires | Task Says | Status |
| ---- | --------------------------- | --------------- | --------- | ------ |
| T1 | Model | unit | unit | ✅ OK |
| T2 | Service | unit | unit | ✅ OK |
| T3 | Service | unit | unit | ✅ OK |
| T4 | Controller + view + rota | integration | integration | ✅ OK |
| T5 | Rota + controller | integration | integration | ✅ OK |
| T6 | Controller + view + rota + layout | integration | integration | ✅ OK |
| T7 | Jornada ponta a ponta + config de teste | e2e | e2e | ✅ OK |
