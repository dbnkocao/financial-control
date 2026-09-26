# Accounts Validation

## Validation: accounts - PASS

**Verdict**: PASS
**Date**: 2026-09-25
**Round**: re-verificação 1 de 3 (rodada 0 foi FAIL)
**Spec**: `.specs/features/accounts/spec.md`
**Diff range**: `fa0095f..HEAD` sem `1b04f5b` (HEAD `1b04f5b`; commits `3ae978b`, `3b7a487`, `fc0ab1a`, `4f18627`, `8cd7655`; o `1b04f5b` só mexe na documentação da authentication e ficou de fora)
**Verifier**: sub-agente independente (autor ≠ verificador), evidence-or-zero

O gate de build está verde: 56 exemplos, 0 falhas, RuboCop sem ofensas e Brakeman sem warnings. A única falha da rodada 0 era o ACCT-02: o teste do `create` não distinguia o usuário da sessão, porque só havia um `User` na tabela. O commit `8cd7655` mexe só no teste. Agora o exemplo tem o usuário do `before` (primeiro), o `owner` da sessão (segundo) e mais um usuário criado depois (terceiro). Rodei de novo A13 (`User.first`) e A13b (`User.last`) em `app/controllers/accounts_controller.rb:13` e os dois morreram em `spec/requests/accounts_spec.rb:43`. O mesmo commit também fixa o 302 no teste sem sessão (`spec/requests/accounts_spec.rb:33`), o que fecha a observação 5 da rodada 0.

Rodei também uma amostra nova de 13 mutações em escopo, unicidade, `attr_readonly` e `permit`, ordem, destroy, texto de confirmação, normalização e formulário. As 13 morreram. Os 12 ACs têm evidência `file:line` que bate com o resultado do spec. O ACCT-10 foi julgado só na parte desta slice (apaga a `Account` e redireciona 303 para `/accounts`). A cascata de `Import`/`Transaction` fica para a slice imports, como diz o Assumptions do spec. Os 3 spec-precision gaps da rodada 0 continuam abertos. São Minor e não reprovam a feature.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1 | ✅ Done | `3ae978b`; model, migration, locale e factory; `spec/models/account_spec.rb` (7 exemplos) |
| T2 | ✅ Done | `3b7a487`; index/new/create; `8cd7655` reforça o teste de dono do `create` (Fix 1 da rodada 0) |
| T3 | ✅ Done | `fc0ab1a`; edit/update |
| T4 | ✅ Done | `4f18627`; destroy com 303 e confirmação; cascata adiada para imports (Assumption) |

---

## Gate Check

- **Gate command**: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"`
- **Exit code**: 0 (a cadeia `&&` chegou ao RSpec, então RuboCop e Brakeman passaram)
- **RuboCop**: 0 ofensas
- **Brakeman**: 0 security warnings, 0 errors
- **RSpec**: 56 examples, 0 failures, 0 pending
- **Test count antes da feature**: 33
- **Test count agora**: 56 (igual à rodada 0; o `8cd7655` muda asserções, não o número de exemplos)
- **Delta**: +23 (7 em `spec/models/account_spec.rb`, 16 em `spec/requests/accounts_spec.rb`)
- **Test integrity**: o `8cd7655` só deixa asserções mais fortes. Troca `user` por `owner` com dois outros usuários presentes e acrescenta `have_http_status(:found)`. Não remove nenhuma asserção.
- **Skipped tests**: nenhum
- **Failures**: nenhuma

---

## Spec-Anchored Acceptance Criteria

| ID | Criterion (WHEN X THEN Y) | Spec-defined outcome | `file:line` + assertion | Result |
| -- | ------------------------- | -------------------- | ----------------------- | ------ |
| ACCT-01 | sem `Account`, abre `/accounts` | lista vazia com "Nova conta" apontando para `/accounts/new` | `spec/requests/accounts_spec.rb:12` `have_http_status(:ok)`; `:13` `assert_select "a[href=?]", new_account_path, text: "Nova conta"`; `:14` `assert_select "tbody tr", count: 0` | ✅ PASS |
| ACCT-02 | `POST /accounts` válido | grava a `Account` para o usuário da sessão, 302 para `/accounts` | `spec/requests/accounts_spec.rb:44-46` sessão do `owner`, com um usuário antes e outro depois; `:48` `change(Account, :count).by(1)`; `:51` `[account.user, account.name, account.kind] == [owner, "Nubank", "nubank_card"]`; `:52` `have_http_status(:found)`; `:53` `redirect_to(accounts_path)` | ✅ PASS (A13 e A13b agora morrem) |
| ACCT-03 | nome repetido no mesmo usuário, sem diferenciar maiúsculas | 422, erro no campo nome, não grava | request: `spec/requests/accounts_spec.rb:57` "Nubank" gravado; `:59` `"nubank"` `not_to change(Account, :count)`; `:61` `have_http_status(:unprocessable_content)`; `:62` `assert_select "#name_error"`. Model: `spec/models/account_spec.rb:11` `not_to be_valid`; `:12` `errors[:name]` presente | ✅ PASS (ver precisão 1) |
| ACCT-04 | outro usuário tem o mesmo nome | aceita o cadastro | `spec/models/account_spec.rb:16` "Nubank" de outro usuário; `:18` `expect(build(:account, user: user, name: "Nubank")).to be_valid` | ✅ PASS (nível model) |
| ACCT-05 | `name` vazio ou `kind` fora do enum | 422, erro no campo, não grava | nome vazio: `spec/requests/accounts_spec.rb:66` `not_to change`; `:68` 422; `:69` `assert_select "#name_error"`. `kind` "itau": `:73` `not_to change`; `:75` 422; `:76` `assert_select "#kind_error"`. Model: `spec/models/account_spec.rb:24-25`, `:41-42` | ✅ PASS (ver precisão 1) |
| ACCT-06 | `/accounts` lista só as contas do usuário, por nome, com nome e rótulo | só as do usuário; ordem por nome; nome + rótulo | `spec/requests/accounts_spec.rb:18-20` "XP" criada antes de "Nubank", mais uma conta de outro usuário; `:25` `expect(rows).to eq([["Nubank", "Conta Nubank"], ["XP", "Cartão XP"]])` | ✅ PASS (ver precisão 2) |
| ACCT-07 | `PATCH /accounts/:id` com nome válido | grava o nome, 302 para `/accounts` | `spec/requests/accounts_spec.rb:106` `reload.name == "Nubank PF"`; `:107` `have_http_status(:found)`; `:108` `redirect_to(accounts_path)` | ✅ PASS |
| ACCT-08 | `PATCH` traz `kind` | mantém o `kind` original | request: `spec/requests/accounts_spec.rb:114` envia `kind: "xp_card"`; `:116` `reload.kind == "nubank_checking"`. Model: `spec/models/account_spec.rb:48` `raise_error(ActiveRecord::ReadonlyAttributeError)`; `:49` `reload.kind == "nubank_checking"` | ✅ PASS |
| ACCT-09 | formulário de edição | sem campo `kind` | `spec/requests/accounts_spec.rb:87` `assert_select "[name=?]", "account[name]"`; `:88` `assert_select "[name=?]", "account[kind]", count: 0` | ✅ PASS |
| ACCT-10 | `DELETE /accounts/:id` confirmado | apaga a `Account`, 303 para `/accounts` (parte desta slice) | `spec/requests/accounts_spec.rb:144` `change(Account, :count).by(-1)`; `:146` `Account.exists?(account.id) == false`; `:147` `have_http_status(:see_other)`; `:148` `redirect_to(accounts_path)`. Confirmação (Assumption): `:156-157` `assert_select "form[action=?][data-turbo-confirm=?]", account_path(account), "Apagar a conta Nubank e todas as transações dela?"` | ✅ PASS nesta slice; cascata adiada para imports |
| ACCT-11 | `:id` de outro usuário em edit, update ou destroy | 404, nada muda | edit: `spec/requests/accounts_spec.rb:96` `have_http_status(:not_found)`. update: `:135` 404; `:136` `reload.name == "Nubank"`. destroy: `:163` `not_to change(Account, :count)`; `:165` 404 | ✅ PASS |
| ACCT-12 | `name` com espaços nas pontas | grava sem eles e compara sem eles | `spec/models/account_spec.rb:32` `user.accounts.first.name == "Nubank"` (gravado de `" Nubank "`); `:33` `"nubank "` `not_to be_valid` | ✅ PASS |

**Status**: ✅ 12/12 ACs discriminam o resultado do spec. ⚠️ Há 3 spec-precision gaps, listados abaixo.

**Fora dos ACs, mas no escopo das tarefas**: `GET /accounts` sem sessão agora fixa o 302 (`spec/requests/accounts_spec.rb:33` `have_http_status(:found)`; `:34` `redirect_to(new_session_path)`). `PATCH` com nome vazio responde 422 com erro e não grava (`:125-127`).

### Spec-precision gaps

São decisões do spec, não lacunas de teste. Não reprovam a feature sozinhas.

1. **ACCT-03 e ACCT-05, "erro no campo"**: o spec não dá o texto do erro. Os testes só verificam que `#name_error` e `#kind_error` existem.
2. **ACCT-06, "ordenadas por nome"**: o spec não diz se a ordem diferencia maiúsculas nem qual collation vale. O código usa `order(:name)` (`app/models/account.rb:10`), que segue a collation do banco. "Nubank" e "XP" ficam na mesma ordem em qualquer collation.
3. **Aviso depois de criar, editar e apagar**: o Assumptions diz "com aviso", mas não dá o texto. O código usa "Conta criada", "Conta atualizada" e "Conta apagada" (`app/controllers/accounts_controller.rb:16,27,35`), e nenhum teste verifica o flash.

---

## Discrimination Sensor

Worktree temporário em `scratchpad/verify-wt` (HEAD `1b04f5b`, com o mesmo código e os mesmos testes de accounts que `8cd7655`). Apliquei uma mutação por vez com `sed` e revertia com `git -C <wt> checkout -- .`. Cada mutação rodou `spec/models/account_spec.rb spec/requests/accounts_spec.rb` via `docker run` na rede `financial-control_default`. Linha de base no worktree: 23 examples, 0 failures.

| # | Mutation | File:line | Killed? | Killed by |
| - | -------- | --------- | ------- | --------- |
| A13 | `create` grava para `User.first` em vez de `Current.user` | `app/controllers/accounts_controller.rb:13` | ✅ Killed (sobrevivia na rodada 0) | `accounts_spec.rb:43` |
| A13b | `create` grava para `User.last` | `app/controllers/accounts_controller.rb:13` | ✅ Killed (sobrevivia na rodada 0) | `accounts_spec.rb:43` |
| A13c | `create` grava para `User.order(:id).second` (a posição exata do `owner` no exemplo) | `app/controllers/accounts_controller.rb:13` | ✅ Killed | `accounts_spec.rb:56`, `:65`, `:72` (nesses exemplos só há um `User`, então `second` é `nil`) |
| B1 | `Current.user.accounts.find` → `Account.find` | `app/controllers/accounts_controller.rb:40` | ✅ Killed | `accounts_spec.rb:91`, `:130`, `:160` |
| B2 | index sem escopo (`Account.alphabetically`) | `app/controllers/accounts_controller.rb:5` | ✅ Killed | `accounts_spec.rb:17` |
| B3 | unicidade `case_sensitive: true` | `app/models/account.rb:4` | ✅ Killed | `account_spec.rb:7`, `:28`; `accounts_spec.rb:56` |
| B4 | unicidade sem `scope: :user_id` | `app/models/account.rb:4` | ✅ Killed | `account_spec.rb:15` |
| B5 | `order(:name)` → `order(name: :desc)` | `app/models/account.rb:10` | ✅ Killed | `accounts_spec.rb:17` |
| B6 | remove `attr_readonly :kind` | `app/models/account.rb:8` | ✅ Killed | `account_spec.rb:45` |
| B7 | `update` permite `[ :name, :kind ]` | `app/controllers/accounts_controller.rb:26` | ✅ Killed | `accounts_spec.rb:111` |
| B8 | `destroy` não apaga (`@account.destroy!` → `@account`) | `app/controllers/accounts_controller.rb:34` | ✅ Killed | `accounts_spec.rb:141` |
| B9 | `destroy` sem `status: :see_other` (302) | `app/controllers/accounts_controller.rb:35` | ✅ Killed | `accounts_spec.rb:141` |
| B10 | confirmação sem o nome da conta ("Apagar a conta e todas...") | `app/views/accounts/index.html.erb:24` | ✅ Killed | `accounts_spec.rb:151` |
| B11 | `normalizes :name` sem `strip` | `app/models/account.rb:12` | ✅ Killed | `account_spec.rb:28` |
| B12 | formulário mostra `kind` também na edição (`if true`) | `app/views/accounts/_form.html.erb:8` | ✅ Killed | `accounts_spec.rb:81` |

**Sensor depth**: expandido (integridade de dados por usuário, AD-005). Rodei de novo as 2 sobreviventes da rodada 0, mais 13 mutações novas.
**Sensor result**: 15/15 mortas. Sensor PASS.

**Nota sobre A13c**: o exemplo de `:43` não mata uma mutação que escolhe exatamente a posição do `owner` (segundo `User`). Quem mata são os outros exemplos de `POST`. Essa mutação é artificial, porque nenhum código real escolhe "o segundo usuário". Por isso não conta como gap.

**Isolation check**: o `git status --porcelain` do repositório real ficou igual ao baseline antes e depois do sensor (` M .agents/.skill-lock.json`, ` M .agents/.skill-lock.json.backup`, `?? .claude/skills/rails-dev/`, `?? .specs/features/accounts/validation.md`). Removi o worktree com `git worktree remove --force`, e `git worktree list` mostra só o principal. Não usei `git stash`.

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ O controller CRUD tem 46 linhas e o model tem 18; o `8cd7655` muda só o teste |
| Surgical changes | ✅ O Fix 1 mexe em 1 arquivo de teste, com +6 e -1 linhas |
| No scope creep | ✅ Sem `show`; `resources :accounts, only: %i[ index new create edit update destroy ]` (`config/routes.rb:6`) |
| Matches patterns | ✅ Lookup escopado em `Current.user.accounts` (`accounts_controller.rb:5,9,13,40`) |
| Spec-anchored outcome check | ✅ Status, destinos, dono, textos de confirmação e rótulos batem com o spec |
| Per-layer Coverage Expectation | ✅ Model 1:1 com os ACs de validação e o edge case; request cobre o caminho feliz, o 422 e o 404 de outro usuário em todas as rotas com `:id`, e o 302 sem sessão |
| Every test maps to a spec requirement | ✅ Os 23 exemplos mapeiam para ACCT-01..12, os Assumptions de rótulo e de confirmação, o AD-005/AUTH-09 (sem sessão) e o erro de edição do T3 |
| Documented guidelines followed | ✅ `~/.claude/rules/principles.md`, `~/.claude/rules/cli.md`, skill `rails-dev` |

---

## Edge Cases

- [x] `name` com espaços nas pontas é gravado sem eles e comparado sem eles (`spec/models/account_spec.rb:28-34`; B11 morto)

---

## Fix Plans

Nenhum fix bloqueante. O Fix 1 da rodada 0 foi resolvido em `8cd7655`.

---

## Ranked Gaps

1. **Spec-precision 3 (Minor)**: o texto do aviso depois de criar, editar e apagar não está no spec nem nos testes - `app/controllers/accounts_controller.rb:16,27,35`.
2. **Spec-precision 1 (Minor)**: o texto do erro de nome e de `kind` não está no spec - `spec/requests/accounts_spec.rb:62,69,76`.
3. **Spec-precision 2 (Minor)**: a ordem por nome não diz se diferencia maiúsculas nem qual collation vale - `app/models/account.rb:10`.

**Adiado, não é gap**: cascata de `Import`/`Transaction` do ACCT-10, que vai ser verificada na slice imports (Assumptions do spec).

---

## Requirement Traceability Update

O Verifier só escreve este arquivo. O orquestrador aplica esta atualização ao `spec.md`.

| Requirement | Previous Status | New Status |
| ----------- | --------------- | ---------- |
| ACCT-01 | Implementing | ✅ Verified |
| ACCT-02 | Implementing (❌ Needs Fix na rodada 0) | ✅ Verified |
| ACCT-03 | Implementing | ✅ Verified |
| ACCT-04 | Implementing | ✅ Verified |
| ACCT-05 | Implementing | ✅ Verified |
| ACCT-06 | Implementing | ✅ Verified |
| ACCT-07 | Implementing | ✅ Verified |
| ACCT-08 | Implementing | ✅ Verified |
| ACCT-09 | Implementing | ✅ Verified |
| ACCT-10 | Implementing | ✅ Verified nesta slice (apagar + 303); cascata pendente na slice imports |
| ACCT-11 | Implementing | ✅ Verified |
| ACCT-12 | Implementing | ✅ Verified |

---

## Round History

| Round | Date | HEAD | Gate | Sensor | Verdict | Gaps |
| ----- | ---- | ---- | ---- | ------ | ------- | ---- |
| 0 | 2026-09-25 | `4f18627` | 56 passed, 0 failed | 19/21 mortas (A13 e A13b sobreviveram) | FAIL | dono da conta no `create` sem discriminação (ACCT-02) |
| 1 | 2026-09-25 | `1b04f5b` (fix em `8cd7655`) | 56 passed, 0 failed | 15/15 mortas (A13 e A13b agora morrem) | PASS | só os 3 spec-precision gaps (Minor) |

---

## Summary

**Overall**: ✅ Ready

**Spec-anchored check**: 12/12 ACs discriminam o resultado do spec; 3 spec-precision gaps (Minor).
**Sensor**: 15/15 mortas
**Gate**: 56 passed, 0 failed; RuboCop e Brakeman limpos

**What works**: a lista mostra só as contas do usuário, em ordem de nome, com o rótulo em português. O cadastro grava a conta para o usuário da sessão, e agora isso tem prova com outros usuários na tabela. Cadastro, edição e exclusão respondem com os status do spec (302, 302 e 303) e voltam para `/accounts`. Nome repetido sem diferenciar maiúsculas, nome vazio e `kind` fora do enum dão 422 com erro no campo e não gravam. O `kind` não muda depois de criado e não aparece na edição. Conta de outro usuário dá 404 em `edit`, `update` e `destroy`, sem mexer em nada.

**Next steps**: o orquestrador aplica o Traceability Update ao `spec.md`. Os 3 spec-precision gaps ficam para o dono do spec decidir; eles já estão registrados como lições L-009 e L-010.
