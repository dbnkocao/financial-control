# Categories Validation

## Validation: categories - PASS

**Verdict**: PASS
**Date**: 2026-09-26
**Round**: rodada 2 de 3 (re-verificação depois do commit `6feebf5`)
**Spec**: `.specs/features/categories/spec.md`
**Diff range**: `471dba1..HEAD` (HEAD `6feebf5`; commits `593e21e`, `7cb7627`, `354a036`, `90d6df3`, `0ef8bac`, `eb5dbec`, `3a5a91b`, `ec64424`, `6feebf5`)
**Verifier**: sub-agente independente (autor ≠ verificador), evidence-or-zero

O gate de build está verde: 118 exemplos, 0 falhas, RuboCop sem ofensas e Brakeman sem warnings. O único sobrevivente da rodada 1, o R3, agora morre. O commit `6feebf5` acrescenta ao exemplo da lista (`spec/requests/categories_spec.rb:9`) a asserção `assert_select "a[href=?][class=?]", new_category_path, ApplicationController.helpers.button_classes(:primary), text: "Nova categoria"` (`spec/requests/categories_spec.rb:25-26`). Apagar o botão do cabeçalho (`app/views/categories/index.html.erb:6`) derruba esse exemplo, e trocar a variante do botão para `:secondary` (R3b) também.

A amostra nova desta rodada tem 14 mutações, e todas morreram. Ela cobre o M5b, o M21, o estado vazio, a transação do `UserRegistration`, o escopo por usuário, a ordem e o status do destroy. Os 11 ACs em escopo têm evidência `file:line` com asserção que bate com o resultado do spec. O CAT-09 fica para a slice imports, porque a tabela `transactions` ainda não existe, e conta como adiado, não como gap. Os 3 spec-precision gaps continuam registrados. São Minor e não reprovam a feature.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1 | ✅ Done | `593e21e`; `spec/models/category_spec.rb` |
| T2 | ✅ Done | `7cb7627`; `spec/models/category_rule_spec.rb` |
| T3 | ✅ Done | `354a036` + `ec64424`; o CAT-04 discrimina `User.first` e `User.last` |
| T4 | ✅ Done | `90d6df3`; `UserRegistration` com `defaults` injetado |
| T5 | ✅ Done | `0ef8bac` + `ec64424` + `6feebf5`; o estado vazio e o botão do cabeçalho com a lista cheia agora têm teste |
| T6 | ✅ Done | `eb5dbec` + `ec64424`; o formulário confere os rótulos das opções de `kind` |
| T7 | ✅ Done | `3a5a91b`; destroy com 303 e confirmação |

---

## Gate Check

- **Gate command**: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"`
- **Exit code**: 0
- **RuboCop**: 74 files inspected, no offenses detected
- **Brakeman**: 0 security warnings, 0 errors
- **RSpec**: 118 examples, 0 failures (bate com os 118 esperados)
- **Test count antes da feature**: 85
- **Test count agora**: 118, delta +33. O `6feebf5` não acrescenta exemplo, só uma asserção num exemplo que já existia
- **Test integrity**: o `6feebf5` só acrescenta 2 linhas em `spec/requests/categories_spec.rb:25-26`. Nenhuma asserção existente mudou ou foi removida
- **Skipped tests**: nenhum
- **Failures**: nenhuma

---

## Spec-Anchored Acceptance Criteria

As linhas de `spec/requests/categories_spec.rb` depois da `:24` andaram 2 posições em relação à rodada 1, por causa das duas linhas novas. As citações abaixo usam a numeração do HEAD `6feebf5`.

| ID | Criterion (WHEN X THEN Y) | Spec-defined outcome | `file:line` + assertion | Result |
| -- | ------------------------- | -------------------- | ----------------------- | ------ |
| CAT-01 | `User` é cadastrado | 13 categorias da lista padrão com os `kind` indicados | `spec/services/default_categories_spec.rb:9-23` `expect(user.categories.pluck(:name, :kind)).to contain_exactly([ "Mercado", "expense" ], ..., [ "Transferência", "transfer" ], [ "Receita", "income" ])`. Ponta a ponta: `spec/requests/registrations_spec.rb:80` `eq(13)`; `spec/services/user_registration_spec.rb:33` `eq(13)` | ✅ PASS |
| CAT-02 | `User` é cadastrado | 4 `CategoryRule` padrão, todas apontando para a Transferência dele | `spec/services/default_categories_spec.rb:30-35` `contain_exactly("Pagamento de fatura", "Pagamento em ", "Pagamentos Validos Normais", "Pagamento de boleto efetuado - BANCO XP")`; `:36` `expect(user.category_rules.map(&:category)).to all(eq(transfer))`. Ponta a ponta: `spec/requests/registrations_spec.rb:81` `eq(4)` | ✅ PASS |
| CAT-03 | criação de categoria ou regra padrão falha | não grava `User`, categoria nem regra (mesma transação) | `spec/services/user_registration_spec.rb:7-12` `defaults` que cria "Mercado" e levanta erro; `:15` `raise_error(RuntimeError)`; `:16` `not_change(User, :count).and not_change(Category, :count).and not_change(CategoryRule, :count)` | ✅ PASS (T1 morto; ver precisão 3) |
| CAT-04 | criar padrões de um usuário | não afeta as categorias de outro usuário | `spec/services/default_categories_spec.rb:40-42` `other` com padrões e foto `before`; `:44-45` `user` entre dois usuários; `:49` `expect([other.categories.pluck(:id, :name), other.category_rules.pluck(:id, :pattern, :category_id)]).to eq(before)`; `:50` `expect(user.categories.count).to eq(13)` | ✅ PASS (M5b morto) |
| CAT-05 | `POST /categories` válido | grava a `Category` do usuário da sessão, 302 para `/categories` | `spec/requests/categories_spec.rb:61-63` `owner` entre o `user` do `before` e um usuário criado depois; `:65` `change(Category, :count).by(1)`; `:68` `eq([ owner, "Farmácia", "expense" ])`; `:69` `have_http_status(:found)`; `:70` `redirect_to(categories_path)` | ✅ PASS (S3 morto) |
| CAT-06 | nome repetido no mesmo usuário, sem diferenciar maiúsculas | 422, erro no campo nome, não grava | `spec/requests/categories_spec.rb:74` "Mercado"; `:76` `"mercado"` `not_to change(Category, :count)`; `:78` `have_http_status(:unprocessable_content)`; `:79` `assert_select "#name_error"`. Model: `spec/models/category_spec.rb:11-12`, `:18` | ✅ PASS (ver precisão 1) |
| CAT-07 | `name` vazio ou `kind` fora do enum | 422, erro no campo, não grava | nome vazio: `spec/requests/categories_spec.rb:83` `not_to change`; `:85` 422; `:86` `#name_error`. `kind` "poupanca": `:90` `not_to change`; `:92` 422; `:93` `#kind_error`. Model: `spec/models/category_spec.rb:24-25`, `:39-40` | ✅ PASS (ver precisão 1) |
| CAT-08 | `PATCH /categories/:id` com `name` e `kind` válidos | grava os dois, 302 para `/categories` | `spec/requests/categories_spec.rb:103` `expect(category.reload.slice(:name, :kind)).to eq("name" => "Remédios", "kind" => "transfer")`; `:104` `have_http_status(:found)`; `:105` `redirect_to(categories_path)` | ✅ PASS |
| CAT-09 | apagar `Category` com transações | `category_id` e `category_source` nulos | - | ⏭️ Adiado para a slice imports (a tabela `transactions` não existe; ver rastreabilidade do spec) |
| CAT-10 | apagar `Category` | apaga as `CategoryRule` dela, 303 para `/categories` | `spec/requests/categories_spec.rb:155-156` `change(Category, :count).by(-1).and change(CategoryRule, :count).by(-1)`; `:158` `have_http_status(:see_other)`; `:159` `redirect_to(categories_path)`. Model: `spec/models/category_rule_spec.rb:11`, `:13`. Edge case Transferência: `spec/requests/categories_spec.rb:168` `eq(0)`; `:169` `eq(12)` | ✅ PASS (D1 morto) |
| CAT-11 | `:id` de outro usuário em edit, update ou destroy | 404, nada muda | edit: `spec/requests/categories_spec.rb:146` `have_http_status(:not_found)`. update: `:123` 404; `:124` `reload.slice(:name, :kind) == {"name" => "Farmácia", "kind" => "expense"}`. destroy: `:186-187` `not_to change(Category, :count).and not_change(CategoryRule, :count)`; `:189` 404 | ✅ PASS (S2 morto) |
| CAT-12 | `/categories` | só as do usuário, agrupadas por `kind` (expense → transfer → income), ordenadas por nome | `spec/requests/categories_spec.rb:10-14` 4 categorias fora de ordem mais uma de outro usuário; `:19-24` `expect(rows).to eq([["Alimentação fora", "Despesa"], ["Mercado", "Despesa"], ["Transferência", "Transferência"], ["Receita", "Receita"]])`. Model: `spec/models/category_spec.rb:57` | ✅ PASS (S1, O1 mortos; ver precisão 2) |

**Status**: ✅ 11/11 ACs em escopo discriminam o resultado do spec. O CAT-09 está adiado. ⚠️ Os 3 spec-precision gaps continuam registrados abaixo.

**Fora dos ACs, mas no escopo das tarefas**:

- Botão "Nova categoria" do cabeçalho com a lista cheia (T5), novo nesta rodada: `spec/requests/categories_spec.rb:25-26` `assert_select "a[href=?][class=?]", new_category_path, ApplicationController.helpers.button_classes(:primary), text: "Nova categoria"`. R3 e R3b mortos.
- Estado vazio (T5): `spec/requests/categories_spec.rb:32` `assert_select "[data-component=empty-state]"`; `:33` texto "Nenhuma categoria cadastrada"; `:34` `a[href=?]` para `new_category_path` com o texto "Nova categoria"; `:36` `assert_select "table", count: 0`. E1 e E2 mortos.
- Rótulos das opções de `kind` (T5/T6): `spec/requests/categories_spec.rb:139-140` `expect(options).to include([ "Despesa", "expense" ], [ "Transferência", "transfer" ], [ "Receita", "income" ])`. M21 morto.
- Continuam valendo:
  - `strip`: `spec/models/category_spec.rb:31`.
  - Espaço final do padrão: `spec/models/category_rule_spec.rb:19`.
  - Confirmação: `spec/requests/categories_spec.rb:177-179`.
  - Link no `nav`: `:42`.
  - Sem sessão: `:50-51`.
  - `PATCH` com nome vazio: `:113-115`.
  - `UserRegistration` com usuário inválido: `spec/services/user_registration_spec.rb:23-27`.

### Spec-precision gaps

São decisões do spec, não lacunas de teste, e todas são Minor. Não reprovam a feature.

1. **CAT-06 e CAT-07, "erro no campo"**: o spec não dá o texto do erro, e os testes só verificam que `#name_error` e `#kind_error` existem. O mesmo vale para os avisos "Categoria criada", "Categoria atualizada" e "Categoria apagada" (`app/controllers/categories_controller.rb:16,27,35`), que nenhum teste confere.
2. **CAT-12, "ordenadas por nome"**: o spec não diz se a ordem diferencia maiúsculas nem qual collation vale para nomes com acento ("Educação", "Saúde", "Alimentação fora"). O código usa `order(:name)` (`app/models/category.rb:11`).
3. **CAT-03, resposta HTTP do cadastro quando os padrões falham**: o AC define o estado do banco, mas não o que `POST /registration` responde. Hoje a exceção sobe de `app/services/user_registration.rb:10`, e o controller (`app/controllers/registrations_controller.rb:11`) não a trata, o que dá 500.

---

## Discrimination Sensor

Usei um worktree temporário em `scratchpad/verify-wt`, com HEAD em `6feebf5`. Apliquei uma mutação por vez, com substituição exata de texto que só valia se o trecho aparecesse uma única vez no arquivo. Depois de cada uma, revertia com `git -C <wt> checkout -- .` e conferia que o `git status --porcelain` do worktree voltava vazio. Cada mutação rodou os 6 arquivos de spec da feature via `docker run` na rede `financial-control_default`:

- `spec/models/category_spec.rb`
- `spec/models/category_rule_spec.rb`
- `spec/services/default_categories_spec.rb`
- `spec/services/user_registration_spec.rb`
- `spec/requests/categories_spec.rb`
- `spec/requests/registrations_spec.rb`

A linha de base sem mutação deu 41 examples, 0 failures.

| # | Mutation | File:line | Killed? | Killed by |
| - | -------- | --------- | ------- | --------- |
| R3 | cabeçalho sem o botão "Nova categoria" quando há categorias | `app/views/categories/index.html.erb:6` | ✅ Killed (sobrevivia na rodada 1) | `categories_spec.rb:9` |
| R3b | botão do cabeçalho com `variant: :secondary` | `app/views/categories/index.html.erb:6` | ✅ Killed | `categories_spec.rb:9` |
| M5b | `create_for` grava as categorias em `User.last` | `app/services/default_categories.rb:28` | ✅ Killed | `default_categories_spec.rb:39` |
| M21 | `kind_options` com o valor cru (`[ kind, kind ]`) como rótulo | `app/models/category.rb:15` | ✅ Killed | `categories_spec.rb:129` |
| E1 | estado vazio com outra mensagem ("Nenhuma conta cadastrada") | `app/views/categories/index.html.erb:27` | ✅ Killed | `categories_spec.rb:29` |
| E2 | estado vazio sem o botão "Nova categoria" | `app/views/categories/index.html.erb:28` | ✅ Killed | `categories_spec.rb:29` |
| T1 | `UserRegistration` sem `ActiveRecord::Base.transaction` (vira `begin`) | `app/services/user_registration.rb:8` | ✅ Killed | `user_registration_spec.rb:6` |
| T2 | `UserRegistration#save` sem a chamada `@defaults.create_for(@user)` | `app/services/user_registration.rb:10` | ✅ Killed | `user_registration_spec.rb:6`, `:30`; `registrations_spec.rb:76` |
| S1 | `index` com `Category.ordered`, sem escopo | `app/controllers/categories_controller.rb:5` | ✅ Killed | `categories_spec.rb:9` |
| S2 | `set_category` com `Category.find`, sem escopo | `app/controllers/categories_controller.rb:40` | ✅ Killed | `categories_spec.rb:118`, `:143`, `:182` |
| S3 | `create` grava para `User.first` | `app/controllers/categories_controller.rb:13` | ✅ Killed | `categories_spec.rb:60` |
| O1 | ordem por nome invertida (`order(name: :desc)`) | `app/models/category.rb:11` | ✅ Killed | `category_spec.rb:51`; `categories_spec.rb:9` |
| D1 | `destroy` sem `status: :see_other` (redireciona 302) | `app/controllers/categories_controller.rb:35` | ✅ Killed | `categories_spec.rb:151` |

Foram 14 execuções no total: 1 de linha de base e 13 mutantes.

**Sensor depth**: expandido, pelo mesmo critério das rodadas anteriores: integridade de dados por usuário e transação do cadastro (AD-005). Foram 13 mutações, todas mortas.
**Sensor result**: ✅ PASS, 13/13 mortas. O R3 da rodada 1 morre.

**Isolation check**: o `git status --porcelain` do repositório real mostrava ` M .specs/LESSONS.md`, ` M .specs/lessons.json` e `?? .specs/features/categories/validation.md` antes do sensor, e mostrou o mesmo depois. O worktree terminou limpo e foi removido com `git worktree remove --force`. `git worktree list` mostra só o principal. Não usei `git stash`.

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ O `6feebf5` só acrescenta 2 linhas de teste |
| Surgical changes | ✅ Só `spec/requests/categories_spec.rb` mudou |
| No scope creep | ✅ |
| Matches patterns | ✅ Mesma asserção de `spec/requests/account_pages_spec.rb:30` |
| Spec-anchored outcome check | ✅ |
| Per-layer Coverage Expectation | ✅ Rotas: caminho feliz, 422 e 404 cobertos. Os dois ramos do `index`, lista cheia e vazia, têm teste |
| Every test maps to a spec requirement | ✅ A asserção nova mapeia para o botão de criação do T5 |
| Documented guidelines followed | ✅ `~/.claude/rules/principles.md`, `~/.claude/rules/cli.md`, skill `rails-dev` com as exceções da memória |

---

## Edge Cases

- [x] Apagar Transferência apaga as 4 regras padrão junto (`spec/requests/categories_spec.rb:162-170`)
- [ ] AC 5 (CAT-09) sobre categoria sem transações: adiado junto com o CAT-09. O destroy comum está coberto pelo CAT-10

---

## Fix Plans

Nenhum fix obrigatório. Os 3 spec-precision gaps são decisões do spec, ficam para o dono do spec e não bloqueiam o PASS.

---

## Ranked Gaps

1. **Spec-precision 3 (Minor)**: a resposta HTTP de `POST /registration` quando os padrões falham não está definida. Hoje dá 500 (`app/controllers/registrations_controller.rb:11`).
2. **Spec-precision 1 (Minor)**: o texto do erro de campo e dos avisos não está no spec (`spec/requests/categories_spec.rb:79,86,93`; `app/controllers/categories_controller.rb:16,27,35`).
3. **Spec-precision 2 (Minor)**: a ordem por nome não diz qual collation vale para nomes com acento (`app/models/category.rb:11`).

**Adiado, não é gap**: CAT-09 (descategorizar transações), que vai ser verificado na slice imports.

---

## Requirement Traceability Update

O Verifier só escreve este arquivo. O orquestrador aplica esta atualização ao `spec.md`.

| Requirement | Previous Status | New Status |
| ----------- | --------------- | ---------- |
| CAT-01 | Implementing | ✅ Verified |
| CAT-02 | Implementing | ✅ Verified |
| CAT-03 | Implementing | ✅ Verified |
| CAT-04 | Implementing | ✅ Verified |
| CAT-05 | Implementing | ✅ Verified |
| CAT-06 | Implementing | ✅ Verified |
| CAT-07 | Implementing | ✅ Verified |
| CAT-08 | Implementing | ✅ Verified |
| CAT-09 | In Tasks | In Tasks (adiado para a slice imports) |
| CAT-10 | Implementing | ✅ Verified |
| CAT-11 | Implementing | ✅ Verified |
| CAT-12 | Implementing | ✅ Verified |

---

## Round History

| Round | Commit | Verdict | Sensor | Notas |
| ----- | ------ | ------- | ------ | ----- |
| 0 | `3a5a91b` | FAIL | 27/31 mortas (2 equivalentes, 2 sobreviventes) | M5b (CAT-04, Major); M21 e estado vazio ausente (Minor) |
| 1 | `ec64424` | FAIL | 15/16 mortas (1 sobrevivente) | M5b, M21 e estado vazio resolvidos; R3 novo (botão do cabeçalho, Minor) |
| 2 | `6feebf5` | PASS | 13/13 mortas | R3 resolvido; nenhum sobrevivente novo |

---

## Summary

**Overall**: ✅ Ready

**Spec-anchored check**: 11/11 ACs em escopo discriminam o resultado do spec. O CAT-09 está adiado. Há 3 spec-precision gaps Minor.
**Sensor**: 13 mutações, 13 mortas.
**Gate**: 118 passed, 0 failed.

**What works**:
- Os padrões são criados no cadastro em uma transação, e o dono está preso dos dois lados.
- A unicidade é por usuário e não diferencia maiúsculas.
- O `kind` é validado, e os rótulos em português aparecem na lista e no formulário.
- A lista ordena por `kind` e depois por nome.
- Todas as rotas são escopadas por usuário.
- O destroy apaga as regras da categoria e redireciona com 303.
- Os dois ramos do `index` levam a `/categories/new` e têm teste.

**Next steps**: o orquestrador aplica a rastreabilidade ao `spec.md`. Os 3 spec-precision gaps ficam para o dono do spec decidir.
