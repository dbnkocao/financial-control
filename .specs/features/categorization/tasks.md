# Categorization Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/categorization/spec.md`
**Design**: não há arquivo próprio. Reaproveita o `CategoryMatcher` da slice imports (spec, Assumption "Matcher de regra"). As decisões abaixo ficam nas tarefas.
**Status**: Draft

### Decisões desta slice

- **Consultas de `/transactions`.** Ficam em scopes do `Transaction`: `uncategorized`, `in_reference_month(date)`, `in_category(id)` e `recent_first`. `Transaction.month_from_param("aaaa-mm")` devolve um `Date`, ou `nil` quando o formato é inválido, e aí o filtro é ignorado (CATZ-09). O controller só encadeia.
- **Categorizar à mão** é o verbo de model `Transaction#categorize_manually(category)`, que grava a categoria e `category_source` `manual`.
- **Criar uma regra e aplicá-la** é o service `CategoryRuleCreation.new(user, pattern:, category:).save`. Numa transação, ele grava a regra e percorre as transações sem categoria do usuário que contêm o `pattern`. Cada uma recebe `CategoryMatcher.for(user).category_id_for(description)` com `rule`: vence a regra mais longa entre todas, e não necessariamente a nova (CATZ-22). O service expõe `categorized_count`, que é o N da mensagem.
- **Fila por Turbo Stream.**
  - A linha da fila envia `queue=1`. Nesse caso, o `update` remove a linha (`turbo_stream.remove`) e mostra a oferta de regra, com o `pattern` preenchido com a descrição inteira e editável (CATZ-06).
  - Fora da fila, o `update` substitui a linha (CATZ-07).
- **Navegação.**
  - "Transações" entra no `nav`.
  - "Regras" vira um botão em `/categories`.
  - "Tudo categorizado" linka para `/`, que a slice reports transforma no relatório.
- **Ajustes na spec** (lições L-005 e L-009), feitos no T7:
  - Apagar regra redireciona com 303 (CATZ-20), pelo mesmo critério de AUTH-08, ACCT-10, CAT-10 e IMP-39.
  - O T1 fixa os textos de erro do campo padrão: "Padrão não pode ficar em branco" (CATZ-16) e "Padrão já está em uso" (CATZ-15).

---

## Test Coverage Matrix

> Gerado a partir do código, das guidelines e da spec; confirmar antes do Execute.
>
> Guidelines encontradas:
> - `~/.claude/rules/cli.md` e `~/.claude/rules/principles.md`.
> - skill `rails-dev`, com as exceções da memória: RSpec + FactoryBot, bigint + FK e services.
> - `.specs/STATE.md`, decisões AD-005, AD-006, AD-009 e AD-010.
>
> Lições confirmadas aplicadas:
> - L-005: status exato de todo redirect.
> - L-007: cada ramo de falha tem um AC.
> - L-008: dono testado com outros usuários antes e depois.
> - L-009: textos exatos.
>
> Lições candidatas usadas como checklist:
> - L-011: marcador/classe de componente.
> - L-014: rótulos das opções de select.
> - L-015: todos os ramos de condicional de view.
> - L-016: todas as transições proibidas.
> - L-018: rodar o fluxo real duas vezes para reexecução.
>
> Piso: os specs de imports e categories.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Model (validações, scopes, verbo de categorização) | unit | Toda validação, scope e ramo; 1:1 com os ACs de modelo; edge cases | `spec/models/**/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/models` |
| Service | unit | Todos os ramos (aplica, não sobrescreve, mais longo vence, contagem, rollback); 1:1 com os ACs | `spec/services/**/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/services` |
| Controller / rota / view / Turbo Stream | integration (request spec) | Toda rota: caminho feliz, edge cases e erros (422, 404 de outro usuário, redirect sem sessão); Turbo Stream conferido pela ação e pelo alvo; textos e status da spec | `spec/requests/**/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/requests` |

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

### Phase 2: Fila de transações

```
T4 → T5
```

### Phase 3: Regras pela interface

```
T6 → T7
```

---

## Task Breakdown

### T1: Validações de `CategoryRule`

**What**: Validações do `pattern` do `CategoryRule`:
- `pattern` é obrigatório e único por usuário, sem diferenciar maiúsculas; o índice já existe.
- O `pattern` é gravado como foi digitado, sem `strip`.
- Mensagens em `pt-BR.yml`: "Padrão não pode ficar em branco" e "Padrão já está em uso". Nesta tarefa, os AC 6 e 7 de "Criar regra" na spec passam a citar esses textos.

**Where**: `app/models/category_rule.rb`
**Depends on**: None
**Reuses**: índice `(user_id, lower(pattern))` da slice categories; o padrão de `Category`
**Requirement**: CATZ-15, CATZ-16, CATZ-23

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Model spec: "UBER" com "uber" já no mesmo usuário → inválido, com "Padrão já está em uso"; em outro usuário, válido (CATZ-15)
- [x] Model spec: `pattern` vazio → inválido, com "Padrão não pode ficar em branco" (CATZ-16)
- [x] Model spec: " FULANO " é gravado com os espaços e não colide com "FULANO" (CATZ-23)
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/models spec/services spec/jobs spec/helpers`
- [x] Test count: 4+ exemplos novos, nenhum removido

**Tests**: unit
**Gate**: quick

**Commit**: `feat(categorization): validate category rule patterns`

---

### T2: Scopes de `Transaction` e categorização manual

**What**:
- Scopes `uncategorized`, `in_reference_month(date)`, `in_category(id)` e `recent_first`; o último ordena por `occurred_on` desc e depois `id` desc.
- `Transaction.month_from_param(value)`: devolve `Date` para "aaaa-mm" válido e `nil` para qualquer outro valor.
- `Transaction#categorize_manually(category)`.

**Where**: `app/models/transaction.rb`
**Depends on**: T1
**Reuses**: `Transaction` (slice imports)
**Requirement**: CATZ-01, CATZ-03, CATZ-04, CATZ-05, CATZ-07, CATZ-09

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Model spec: `uncategorized` devolve só as transações com `category_id` nulo (CATZ-01)
- [x] Model spec: `recent_first` ordena por `occurred_on` desc (CATZ-01)
- [x] Model spec: `in_reference_month(Date.new(2026, 8, 1))` devolve só o `reference_month` de agosto de 2026 (CATZ-03)
- [x] Model spec: `in_category(id)` devolve só as transações dessa categoria (CATZ-04)
- [x] Model spec: `month_from_param("2026-08")` devolve 2026-08-01; "2026-13", "agosto" e nil devolvem nil (CATZ-09)
- [x] Model spec: `categorize_manually` grava a categoria e `manual` numa transação sem categoria, e também numa transação `rule`, sobrescrevendo (CATZ-05, CATZ-07)
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/models spec/services spec/jobs spec/helpers`
- [x] Test count: 6+ exemplos novos, nenhum removido

**Tests**: unit
**Gate**: quick

**Commit**: `feat(categorization): transaction filters and manual categorization`

---

### T3: Service `CategoryRuleCreation`

**What**: `CategoryRuleCreation.new(user, pattern:, category:)`.
- `#save` grava a regra e a aplica às transações sem categoria do usuário que contêm o `pattern`, sem diferenciar maiúsculas, tudo numa transação.
- A categoria de cada transação vem do `CategoryMatcher`, considerando todas as regras do usuário.
- Retorna `false` com os erros na regra quando ela é inválida.
- Expõe `rule` e `categorized_count`.

**Where**: `app/services/category_rule_creation.rb`
**Depends on**: T2
**Reuses**: `CategoryMatcher` (`app/services/category_matcher.rb`); scopes do T2
**Requirement**: CATZ-10, CATZ-11, CATZ-13, CATZ-14, CATZ-22, CATZ-23

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Service spec: grava a regra, e as transações sem categoria do usuário cuja descrição contém o `pattern` recebem a categoria e `rule`; `categorized_count` é o número delas (CATZ-10, CATZ-11)
- [x] Service spec: transações já categorizadas, `rule` ou `manual`, não mudam (CATZ-13)
- [x] Service spec: `pattern` "FULANO DE TAL" categoriza "Transferência enviada pelo Pix - FULANO DE TAL - ..." (CATZ-14)
- [x] Service spec: com uma regra "Pix - FULANO DE TAL" já existente para outra categoria, criar "FULANO" aplica a regra mais longa (CATZ-22)
- [x] Service spec: transações de outro usuário com a mesma descrição não mudam
- [x] Service spec: `pattern` inválido → `false`, nenhuma regra gravada e nenhuma transação mudada
- [x] Service spec (correção do Verifier): " FULANO " casa com os espaços e não casa com "FULANOTECH" (CATZ-23)
- [x] Service spec (correção do Verifier): falha ao aplicar desfaz a regra e as categorizações já feitas
- [x] Gate check passes: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"` (fim da Phase 1)
- [x] Test count: 6+ exemplos novos, nenhum removido

**Tests**: unit
**Gate**: build

**Commit**: `feat(categorization): create a rule and apply it to uncategorized transactions`

---

### T4: Lista `/transactions` com filtros

**What**:
- `resources :transactions, only: %i[ index update ]`, com só o `index` nesta tarefa.
- `TransactionsController#index` via `Current.user.transactions`, com os filtros `uncategorized=1`, `month` e `category_id`, e em ordem `recent_first`.
- Views:
  - `table_tag` com data `dd/mm/aaaa`, descrição, conta, valor `R$ 1.234,56` e o seletor de categoria;
  - "Tudo categorizado", com link para `/`, quando a fila está vazia.
- Link "Transações" no `nav`.

**Where**: `app/controllers/transactions_controller.rb`
**Depends on**: None (Phase 1 completa)
**Reuses**: scopes do T2; `table_tag`, `empty_state_tag`, `nav_link_tag`
**Requirement**: CATZ-01, CATZ-02, CATZ-03, CATZ-04, CATZ-09

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Request spec: `/transactions?uncategorized=1` lista só as transações sem categoria do usuário, com outros usuários antes e depois, em ordem de data desc, com data `dd/mm/aaaa`, descrição, conta e `R$ 1.234,56` (CATZ-01)
- [x] Request spec: sem nenhuma transação sem categoria → "Tudo categorizado" com link para `/` e sem tabela (CATZ-02)
- [x] Request spec: `month=2026-08` filtra pelo `reference_month`; `category_id` filtra pela categoria (CATZ-03, CATZ-04)
- [x] Request spec: `month=2026-13` → lista sem o filtro de mês (CATZ-09)
- [x] Request spec: o seletor de categoria de cada linha tem os nomes das categorias do usuário, de qualquer `kind`, e nenhuma categoria de outro usuário
- [x] Request spec: sem sessão → 302 para `/session/new`; o `nav` tem "Transações" com `aria-current`
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec`
- [x] Test count: 7+ exemplos novos, nenhum removido

**Tests**: integration
**Gate**: full

**Commit**: `feat(categorization): transactions list with uncategorized queue`

---

### T5: Categorizar uma transação

**What**: `TransactionsController#update`.
- Busca a transação por `Current.user.transactions.find` e a categoria por `Current.user.categories.find`, e chama `categorize_manually`.
- Com `queue=1`, responde com Turbo Stream que remove a linha e mostra, num alvo fixo da página, a oferta "Criar regra para '<descrição>'?". A oferta é um formulário com o `pattern` preenchido com a descrição inteira e editável, e com a categoria escolhida.
- Sem `queue`, responde com Turbo Stream que substitui a linha.
- Sem Turbo, faz redirect 303 de volta para a lista.

**Where**: `app/controllers/transactions_controller.rb` (modify)
**Depends on**: T4
**Reuses**: `categorize_manually` (T2)
**Requirement**: CATZ-05, CATZ-06, CATZ-07, CATZ-08

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Request spec: `PATCH /transactions/:id` grava a categoria e `manual` (CATZ-05)
- [x] Request spec: com `queue=1`, a resposta Turbo Stream remove `#transaction_<id>` e tem a oferta "Criar regra para '<descrição>'?" com `category_rule[pattern]` igual à descrição inteira e a categoria escolhida selecionada (CATZ-06)
- [x] Request spec: numa transação `rule`, sem `queue`, a categoria é sobrescrita, a origem vira `manual` e a resposta substitui `#transaction_<id>` (CATZ-07)
- [x] Request spec (correção do Verifier): a linha substituída tem a descrição e a categoria nova selecionada, sem `queue` (CATZ-07)
- [x] Request spec (correção do Verifier): sem Turbo, redirect 303 para a fila ou para a lista completa
- [x] Request spec: transação de outro usuário, ou `category_id` de outro usuário → 404, nada muda (CATZ-08)
- [x] Gate check passes: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"` (fim da Phase 2)
- [x] Test count: 5+ exemplos novos, nenhum removido

**Tests**: integration
**Gate**: build

**Commit**: `feat(categorization): categorize a transaction from the queue`

---

### T6: Criar regra pela oferta

**What**:
- `CategoryRulesController#create`; a rota `resources :category_rules, only: %i[ create ]` já nasceu no T5, porque a oferta aponta para ela. O T7 amplia para `index edit update destroy`.
- `CategoryRulesController#create` busca a categoria por `Current.user.categories.find` e usa o `CategoryRuleCreation`.
- Sucesso via Turbo Stream: troca a oferta por "Regra criada, N transações categorizadas" e remove da fila as linhas categorizadas.
- Sucesso sem Turbo: redirect 303 para `/transactions?uncategorized=1` com o mesmo aviso.
- Inválido: 422 com o erro no campo.

**Where**: `app/controllers/category_rules_controller.rb`
**Depends on**: None (Phase 2 completa)
**Reuses**: `CategoryRuleCreation` (T3), `field_tag`
**Requirement**: CATZ-10, CATZ-12, CATZ-15, CATZ-16, CATZ-17

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Request spec: `POST /category_rules` válido grava a regra do usuário da sessão, com outros usuários antes e depois (CATZ-10)
- [x] Request spec: via Turbo Stream, a resposta tem "Regra criada, 2 transações categorizadas", com o N certo, e remove as linhas categorizadas (CATZ-12)
- [x] Request spec: `pattern` repetido → 422 com "Padrão já está em uso"; vazio → 422 com "Padrão não pode ficar em branco"; nada gravado (CATZ-15, CATZ-16)
- [x] Request spec: `category_id` de outro usuário → 404, nada gravado (CATZ-17)
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec`
- [x] Test count: 5+ exemplos novos, nenhum removido

**Tests**: integration
**Gate**: full

**Commit**: `feat(categorization): create a rule from the offer`

---

### T7: Gerenciar regras

**What**:
- `index`: `table_tag` com as regras do usuário ordenadas por `pattern`, cada uma com a categoria. Os padrões são comparados como texto, com a collation padrão do banco.
- `edit` e `update`: `pattern` e categoria, redirect 302 para `/category_rules`, sem tocar em transações.
- `destroy`: apaga só a regra e redireciona 303 para `/category_rules`.
- Botão "Regras" em `/categories`.
- Nesta tarefa, a spec muda o AC 3 de "Gerenciar regras" de 302 para 303 e registra a mudança nas Assumptions.

**Where**: `app/controllers/category_rules_controller.rb` (modify)
**Depends on**: T6
**Reuses**: `table_tag`, `field_tag`, `action_button_tag`, `link_button_tag`
**Requirement**: CATZ-18, CATZ-19, CATZ-20, CATZ-21, CATZ-24

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Request spec: `/category_rules` lista só as regras do usuário, ordenadas por `pattern`, com o nome da categoria (CATZ-18)
- [x] Request spec: `PATCH /category_rules/:id` válido grava o `pattern` e a categoria, redireciona 302 para `/category_rules`, e as transações categorizadas pela regra não mudam (CATZ-19)
- [x] Request spec: `DELETE /category_rules/:id` apaga a regra, as transações dela continuam na categoria, e o redirect é 303 para `/category_rules` (CATZ-20)
- [x] Request spec: `edit`, `update` e `destroy` de regra de outro usuário → 404 (CATZ-21)
- [x] Request spec (correção do Verifier): `update` com `category_id` de outro usuário → 404, regra não muda (CATZ-24)
- [x] Request spec: `/categories` tem o botão "Regras" para `/category_rules`
- [x] Gate check passes: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"` (fim da Phase 3)
- [x] Test count: 6+ exemplos novos, nenhum removido

**Tests**: integration
**Gate**: build

**Commit**: `feat(categorization): manage category rules`

---

## Phase Execution Map

```
Phase 1 → Phase 2 → Phase 3

Phase 1:  T1 → T2 → T3
Phase 2:  T4 → T5
Phase 3:  T6 → T7
```

São 7 tarefas, que cabem num lote só, então a execução é inline, sem subagentes. Depois do T7, roda o Verifier.

---

## Task Granularity Check

| Task | Scope | Status |
| ---- | ----- | ------ |
| T1: validações da regra | 1 model + locale | ✅ Granular |
| T2: scopes e verbo | 1 model | ✅ Granular |
| T3: criar e aplicar regra | 1 service | ✅ Granular |
| T4: lista | 1 ação + views + rota + link no `nav` | ⚠️ Mesmo padrão dos index anteriores |
| T5: categorizar | 1 ação + Turbo Stream | ✅ Granular |
| T6: criar regra | 1 ação + Turbo Stream | ✅ Granular |
| T7: gerenciar regras | 4 ações CRUD no mesmo controller | ⚠️ CRUD simples, mesmo padrão de categories |

## Diagram-Definition Cross-Check

| Task | Depends On (task body) | Diagram Shows | Status |
| ---- | ---------------------- | ------------- | ------ |
| T1 | None | início da Phase 1 | ✅ Match |
| T2 | T1 | T1 → T2 | ✅ Match |
| T3 | T2 | T2 → T3 | ✅ Match |
| T4 | None (Phase 1 completa) | início da Phase 2 | ✅ Match |
| T5 | T4 | T4 → T5 | ✅ Match |
| T6 | None (Phase 2 completa) | início da Phase 3 | ✅ Match |
| T7 | T6 | T6 → T7 | ✅ Match |

## Test Co-location Validation

| Task | Code Layer Created/Modified | Matrix Requires | Task Says | Status |
| ---- | --------------------------- | --------------- | --------- | ------ |
| T1 | Model | unit | unit | ✅ OK |
| T2 | Model | unit | unit | ✅ OK |
| T3 | Service | unit | unit | ✅ OK |
| T4 | Controller + view + rota | integration | integration | ✅ OK |
| T5 | Controller + Turbo Stream | integration | integration | ✅ OK |
| T6 | Controller + Turbo Stream | integration | integration | ✅ OK |
| T7 | Controller + view | integration | integration | ✅ OK |
