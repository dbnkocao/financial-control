# Categorization Validation

## Validation: categorization - PASS

**Verdict**: PASS
**Date**: 2026-09-26
**Round**: rodada 1 de correção (segunda verificação, de no máximo 3)
**Spec**: `.specs/features/categorization/spec.md` (CATZ-01..24; CATZ-24 é novo)
**Diff range**: `a780f33..HEAD`, com HEAD em `dc6dc48`. São 8 commits: `9104ff9`, `de4f326`, `23b5402`, `f3138c5`, `d4fb097`, `056da73`, `d8d29bc` e o de correção `dc6dc48` ("test(categorization): close verifier gaps"). Eles mexem em 27 arquivos, com +1277 e −35 linhas. O commit de correção só toca `spec/` e `.specs/`; o código de produção não mudou.
**Verifier**: sub-agente independente (autor ≠ verificador), evidence-or-zero

O gate está verde, com 288 exemplos e nenhuma falha. Os 5 mutantes que sobreviveram na rodada 0 (M29, M32, M30, M12 e M31) agora morrem, cada um por um exemplo novo do commit `dc6dc48`. Uma amostra nova de 12 mutações (F01 a F12) também morreu por inteiro. As 24 exigências têm evidência `file:line` com o resultado da spec. Os spec-precision gaps de CATZ-01 e CATZ-02 foram fechados na spec, e o AC que faltava para o `update` de regra com categoria alheia virou CATZ-24.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1 | ✅ Done | `9104ff9` |
| T2 | ✅ Done | `de4f326` |
| T3 | ✅ Done | `23b5402`. A atomicidade agora tem teste (`dc6dc48`, mata M12). O casamento com espaços também (mata M29) |
| T4 | ✅ Done | `f3138c5` |
| T5 | ✅ Done | `d4fb097`. O fallback HTML com 303 agora tem dois testes, fila e lista (`dc6dc48`, mata M31). O conteúdo da linha substituída também (mata M30) |
| T6 | ✅ Done | `056da73` |
| T7 | ✅ Done | `d8d29bc`. CATZ-24 foi acrescentado ao `Requirement` e tem teste (`dc6dc48`, mata M32) |

Todas as caixas de "Done when" do `tasks.md` estão marcadas.

---

## Gate Check

- **Gate command**: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"`
- **Exit code**: 0
- **RuboCop**: sem ofensas (o `&&` seguiu adiante)
- **Brakeman**: Security Warnings: 0, "No warnings found"
- **RSpec**: `288 examples, 0 failures`
- **Test count before feature**: 238. **Rodada 0**: 283. **Agora**: 288. O delta da rodada é +5, igual aos 5 blocos `it` novos de `dc6dc48`: 1 em `spec/requests/category_rules_spec.rb`, 2 em `spec/requests/transactions_spec.rb` e 2 em `spec/services/category_rule_creation_spec.rb`. O delta da feature é +50
- **Test integrity**: `dc6dc48` troca uma asserção, `spec/requests/transactions_spec.rb:153`. Antes era `be_present` no stream `replace`; agora confere a linha dentro do template. É um fortalecimento, não um enfraquecimento. Nenhum `it` foi removido
- **Skipped / failures**: nenhum
- **Deprecation warning**: 1, em `spec/models/import_spec.rb:101` (`expect(call).to raise_error`). É anterior à feature e fica fora do diff

---

## Spec-Anchored Acceptance Criteria

Arquivos de teste:

- `spec/models/category_rule_spec.rb`
- `spec/models/transaction_spec.rb`
- `spec/services/category_rule_creation_spec.rb`
- `spec/requests/transactions_spec.rb`
- `spec/requests/category_rules_spec.rb`

### P1: Fila "Sem categoria"

| Req | Spec-defined outcome | `file:line` + assertion | Result |
| --- | -------------------- | ----------------------- | ------ |
| CATZ-01 | Só as transações do usuário com `category_id` nulo, em `occurred_on` desc, com `dd/mm/aaaa`, descrição, conta e `R$ 1.234,56`, com negativo como `-R$ 65,00` | `spec/requests/transactions_spec.rb:36-39`: `expect(rows).to eq([["20/08/2026","Transferência recebida","Cartão XP","R$ 1.234,56"],["03/08/2026","PADARIA MODELO","Cartão XP","-R$ 65,00"]])`, com usuários antes e depois do dono. Também `spec/models/transaction_spec.rb:76` (`contain_exactly(without)`) e `:84` (`eq([newer, middle, older])`) | ✅ PASS. O formato negativo agora está na spec |
| CATZ-02 | "Tudo categorizado" com link para `/` | `spec/requests/transactions_spec.rb:47-51`: `assert_select "[data-component=empty-state]"`, com `/Tudo categorizado/` e `a[href=?], root_path`, e `table count: 0` | ✅ PASS. A URL agora está na spec e na Assumption "Link relatório" |
| CATZ-03 | Só o `reference_month` do mês pedido | `spec/requests/transactions_spec.rb:69`: `contain_exactly("AGOSTO MERCADO","AGOSTO SEM")`. Também `spec/models/transaction_spec.rb:91` | ✅ PASS |
| CATZ-04 | Só as transações daquela categoria | `spec/requests/transactions_spec.rb:75`: `eq(["AGOSTO MERCADO"])`. Também `spec/models/transaction_spec.rb:99` | ✅ PASS |
| CATZ-05 | Grava a categoria com `category_source` `manual` | `spec/requests/transactions_spec.rb:130`: `slice(...) eq("category_id"=>groceries.id,"category_source"=>"manual")`. Também `spec/models/transaction_spec.rb:121` | ✅ PASS |
| CATZ-06 | Turbo Stream que remove a linha e mostra "Criar regra para '<trecho>'?", com o trecho igual à descrição inteira (Assumption) | `spec/requests/transactions_spec.rb:138-144`: a media type é `text/vnd.turbo-stream.html`, há o stream `remove` para `transaction_<id>`, o texto da oferta é exato, o `category_rule[pattern]` vale a descrição inteira e a categoria escolhida vem `selected` | ✅ PASS |
| CATZ-07 | Sobrescreve, grava `manual` e atualiza a linha via Turbo Stream | `spec/requests/transactions_spec.rb:152-157`: `slice eq("category_id"=>groceries.id,"category_source"=>"manual")`; a linha do `replace` tem `[data, "MERCADO"]`, `option[selected]` com `groceries.id`, nenhum `input[name='queue']`, e não há `remove`. Também `spec/models/transaction_spec.rb:129` | ✅ PASS. O conteúdo da linha agora é conferido, e M30 morre. A spec não descreve a linha atualizada, mas o formato das colunas vem de CATZ-01 e a categoria nova é a própria mudança do AC |
| CATZ-08 | 404 e nada muda, tanto para transação quanto para categoria de outro usuário | `spec/requests/transactions_spec.rb:184-185`: `have_http_status(:not_found)` e `foreign.reload.category_id be_nil`. Também `:193-194` | ✅ PASS |
| CATZ-09 | Mês fora de `aaaa-mm` → o filtro é ignorado | `spec/requests/transactions_spec.rb:81`: `contain_exactly(` das 3 descrições `)`. Também `spec/models/transaction_spec.rb:109`: `["2026-13","2026-8","agosto","",nil]` são todos `nil` | ✅ PASS |

### P1: Criar regra a partir da transação

| Req | Spec-defined outcome | `file:line` + assertion | Result |
| --- | -------------------- | ----------------------- | ------ |
| CATZ-10 | Grava a `CategoryRule` do usuário | `spec/requests/category_rules_spec.rb:26-30`: `change(CategoryRule, :count).by(1)` e `slice eq("user_id"=>owner.id, ...)`, com outros usuários antes e depois. Também `spec/services/category_rule_creation_spec.rb:21-24` | ✅ PASS |
| CATZ-11 | Aplica às transações sem categoria do usuário que contêm o `pattern`, sem diferenciar maiúsculas, com `rule` | `spec/services/category_rule_creation_spec.rb:25-27`: as duas (maiúsculas e minúsculas) estão `all(eq(... "rule"))` e a outra fica `be_nil` | ✅ PASS |
| CATZ-12 | "Regra criada, N transações categorizadas", com o N de AC 2 | `spec/requests/category_rules_spec.rb:44-47`: o template contém `"Regra criada, 2 transações categorizadas"` e os `remove` são exatamente as duas linhas. Também `:33` com o flash `eq("Regra criada, 0 transações categorizadas")` | ✅ PASS |
| CATZ-13 | Nunca altera uma transação já categorizada | `spec/services/category_rule_creation_spec.rb:38-41`: tanto a `rule` quanto a `manual` ficam inalteradas, e `categorized_count eq(0)` | ✅ PASS |
| CATZ-14 | Pix "FULANO DE TAL" categoriza "Transferência enviada pelo Pix - FULANO DE TAL - ..." | `spec/services/category_rule_creation_spec.rb:49`: `eq("category_id"=>transfer.id,"category_source"=>"rule")` | ✅ PASS |
| CATZ-15 | 422 com "Padrão já está em uso" no campo e nada gravado | `spec/requests/category_rules_spec.rb:54-57`: `not_to change(CategoryRule,:count)`, `:unprocessable_content` e `#pattern_error` com `eq("Padrão já está em uso")`. Também `spec/models/category_rule_spec.rb:31` | ✅ PASS |
| CATZ-16 | 422 com "Padrão não pode ficar em branco" no campo e nada gravado | `spec/requests/category_rules_spec.rb:61-64`: `not_to change(...)`, `:unprocessable_content` e `assert_select "#pattern_error", text: "Padrão não pode ficar em branco"`. Também `spec/models/category_rule_spec.rb:44` | ✅ PASS |
| CATZ-17 | 404 para `category_id` de outro usuário, nada gravado | `spec/requests/category_rules_spec.rb:68-70`: `not_to change(...)` e `have_http_status(:not_found)` | ✅ PASS |

### P2: Gerenciar regras

| Req | Spec-defined outcome | `file:line` + assertion | Result |
| --- | -------------------- | ----------------------- | ------ |
| CATZ-18 | Só as regras do usuário, por `pattern`, com o nome da categoria | `spec/requests/category_rules_spec.rb:85-89`: `rows eq([["Atacado Modelo","Mercado"],["Mercado Exemplo","Mercado"],["Pagamento de fatura","Transferência"]])`, com uma regra alheia presente | ✅ PASS |
| CATZ-19 | Grava, redireciona 302 para `/category_rules` e não altera transação | `spec/requests/category_rules_spec.rb:102-106`: `slice eq("pattern"=>"PADARIA", ...)`, `:found`, `redirect_to(category_rules_path)`, a categorizada fica inalterada e a pendente continua `nil` | ✅ PASS |
| CATZ-20 | Mantém a categoria das transações e redireciona 303 | `spec/requests/category_rules_spec.rb:144-148`: `change(...).by(-1)`, `:see_other`, `redirect_to(category_rules_path)` e a transação fica inalterada | ✅ PASS |
| CATZ-21 | 404 em `edit`, `update` e `destroy` de regra alheia | `spec/requests/category_rules_spec.rb:158`, `:164-165` e `:171-173`: `have_http_status(:not_found)`, e nada muda | ✅ PASS |
| CATZ-22 | Vence o `pattern` mais longo entre todas as regras | `spec/services/category_rule_creation_spec.rb:60`: `eq("category_id"=>friends.id,"category_source"=>"rule")` | ✅ PASS |
| CATZ-23 | Grava o `pattern` com os espaços e casa com os espaços | Gravar: `spec/models/category_rule_spec.rb:51` com `eq(" FULANO ")`, e `:19` com `eq("Pagamento em ")`. Casar: `spec/services/category_rule_creation_spec.rb:94-96`: com `" FULANO "`, `spaced.reload.category_id eq(transfer.id)`, `glued` ("LOJA FULANOTECH") `be_nil` e `categorized_count eq(1)` | ✅ PASS. M29 morre |
| CATZ-24 | 404 para `category_id` de outro usuário no `PATCH /category_rules/:id`, regra inalterada | `spec/requests/category_rules_spec.rb:114-115`: `have_http_status(:not_found)` e `rule.reload.slice(:pattern, :category_id) eq("pattern"=>"SUPERMERCADO","category_id"=>groceries.id)` | ✅ PASS. M32 morre |

**Status**: ✅ Os 24 ACs estão cobertos com o resultado da spec. Não há spec-precision gap em aberto.

### Edge Cases

- [x] Padrão mais longo na criação: CATZ-22, `spec/services/category_rule_creation_spec.rb:52`
- [x] Padrão com espaços nas pontas: gravado (`spec/models/category_rule_spec.rb:51`) e casado (`spec/services/category_rule_creation_spec.rb:87`)

### Implicit-Requirement Sweep

- **Auth boundaries.** Estão cobertos CATZ-08, 17, 18, 21 e 24. Todas as buscas por `find` do diff morrem sob mutação sem escopo (M13 a M16 na rodada 0, M32 agora).
- **State transitions.** `nil → manual`, `rule → manual` e `nil → rule` estão cobertas, e `manual/rule` intocadas pela regra também (CATZ-13).
- **Atomicidade.** `spec/services/category_rule_creation_spec.rb:99-111`: a falha na segunda transação desfaz a regra e a primeira categorização.

---

## Spec-Precision Gaps

Nenhum em aberto. Os três da rodada 0 foram tratados assim:

1. **CATZ-02.** A spec agora diz "link para o relatório (`/`)", e há a Assumption "Link 'relatório' antes da slice reports".
2. **CATZ-01.** A spec agora diz "(negativo como `-R$ 65,00`)".
3. **CATZ-07.** A spec continua sem descrever a linha atualizada. O teste agora confere data, descrição, categoria selecionada e a ausência de `queue`, o que decorre de CATZ-01 e da própria mudança de categoria. Não há resultado da spec contrariado, e M30 morre, por isso não conto como gap.

O AC ausente da rodada 0 (`PATCH /category_rules/:id` com `category_id` alheio) virou CATZ-24.

Nota cosmética: o rodapé da tabela de rastreabilidade da spec ainda diz "**Coverage:** 23 total, 23 mapped to tasks", mas agora são 24 linhas. Não afeta o veredito.

---

## Discrimination Sensor

**Sensor depth**: expandido. A rodada 0 rodou 33 mutações; esta rodada re-rodou os 5 sobreviventes e uma amostra nova de 12.

- **Scratch.** `git worktree add <scratchpad>/wt2 HEAD`, e cada mutação foi revertida com `git -C <wt> checkout -- .`. Os testes rodaram com `docker run --rm --network financial-control_default -v <wt>:/app -v financial-control_bundle:/usr/local/bundle -e DATABASE_HOST=db -e DATABASE_USERNAME=financial_control -e DATABASE_PASSWORD=financial_control -w /app financial-control-web bundle exec rspec`.
- **Suíte.** Cada mutação rodou contra a suíte inteira, com os 288 exemplos. O baseline no worktree deu `288 examples, 0 failures`.
- **Isolamento.** O baseline do `git status --porcelain` tinha ` M .specs/LESSONS.md`, ` M .specs/lessons.json` e `?? .specs/features/categorization/validation.md`, da rodada 0. Depois de `git worktree remove --force`, o porcelain é idêntico (diff vazio), e `git worktree list` só mostra a árvore real.

### Re-execução dos sobreviventes da rodada 0

| # | File:line | Mutação | Killed? | Morto por |
| - | --------- | ------- | ------- | --------- |
| M29 | `app/services/category_rule_creation.rb:26` | `rule.pattern.strip.downcase`, que casa sem os espaços das pontas | ✅ | `spec/services/category_rule_creation_spec.rb:87` |
| M32 | `app/controllers/category_rules_controller.rb:30` | `Category.find` sem escopo no `update` da regra | ✅ | `spec/requests/category_rules_spec.rb:109` |
| M30 | `app/views/transactions/update.turbo_stream.erb:6` | a linha do `replace` sai com o seletor vazio (`categories: []`) | ✅ | `spec/requests/transactions_spec.rb:147` |
| M12 | `app/services/category_rule_creation.rb:13` | tira o `ActiveRecord::Base.transaction` | ✅ | `spec/services/category_rule_creation_spec.rb:99` |
| M31 | `app/controllers/transactions_controller.rb:18` | fallback HTML do `update` com 302 em vez de 303 | ✅ | `spec/requests/transactions_spec.rb:160` e `:169` |

### Amostra nova

| # | File:line | Mutação | Killed? | Morto por |
| - | --------- | ------- | ------- | --------- |
| F01 | `app/models/transaction.rb:17` | filtro de `category_id` desligado (`if false`) | ✅ | `spec/requests/transactions_spec.rb:72` |
| F02 | `app/models/transaction.rb:16` | filtro de mês desligado (`if false`) | ✅ | `spec/requests/transactions_spec.rb:66` |
| F03 | `app/services/category_rule_creation.rb:30` | a regra grava `category_source: :manual` | ✅ | `spec/services/category_rule_creation_spec.rb:14`, `:44` e `:52` |
| F04 | `app/controllers/category_rules_controller.rb:31` | `update` redireciona com 303 em vez de 302 | ✅ | `spec/requests/category_rules_spec.rb:94` |
| F05 | `app/views/transactions/update.turbo_stream.erb:4` | a oferta usa o nome da conta em vez da descrição | ✅ | `spec/requests/transactions_spec.rb:133` |
| F06 | `app/views/transactions/_transaction.html.erb:8` | `hidden_field_tag :queue` com `unless queue` | ✅ | `spec/requests/transactions_spec.rb:147` |
| F07 | `app/controllers/transactions_controller.rb:18` | fallback HTML sempre volta para a fila | ✅ | `spec/requests/transactions_spec.rb:169` |
| F08 | `app/views/category_rules/create.turbo_stream.erb:5` | tira o `turbo_stream.remove` das linhas categorizadas | ✅ | `spec/requests/category_rules_spec.rb:36` |
| F09 | `app/controllers/category_rules_controller.rb:34` | `update` inválido responde 200 | ✅ | `spec/requests/category_rules_spec.rb:130` |
| F10 | `app/services/category_rule_creation.rb:29` | `include?` → `start_with?` | ✅ | `spec/services/category_rule_creation_spec.rb:44`, `:52` e `:87` |
| F11 | `app/models/category_rule.rb:7` | `by_pattern` decrescente | ✅ | `spec/requests/category_rules_spec.rb:75` |
| F12 | `app/controllers/transactions_controller.rb:12` | `@queue = true` sempre | ✅ | `spec/requests/transactions_spec.rb:147` e `:169` |

**Result**: 17 de 17 mortas nesta rodada (5 re-execuções e 12 novas). Somando a rodada 0, são 50 mutações, e todas morrem contra a suíte atual. **PASS ✅**

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ Scopes, um verbo de model, um service de 35 linhas e um controller CRUD. A correção não mexeu em produção |
| Surgical changes | ✅ `dc6dc48` só toca 3 arquivos de teste, a spec e o tasks.md |
| No scope creep | ✅ `Transaction.filtered` (`app/models/transaction.rb:13`) é pequeno e fica no model |
| Matches patterns | ✅ Usa `table_tag`, `empty_state_tag`, `field_tag` e `params.expect`, e redirects com o status explícito |
| Spec-anchored outcome check | ✅ Os 24 ACs têm asserção no valor da spec |
| Per-layer Coverage Expectation | ✅ O service tem mapeamento 1:1 com CATZ-10, 11, 13, 14, 22 e 23, mais atomicidade e escopo de usuário. As rotas cobrem sucesso, borda e erro, incluindo o fallback HTML e o 404 de CATZ-24 |
| Every test maps to a requirement | ✅ Os exemplos novos mapeiam para CATZ-07, CATZ-23, CATZ-24 e para o "Done when" do T3 e do T5 |
| Guidelines | ✅ `~/.claude/rules/principles.md` e as exceções da memória (RSpec, FactoryBot, services). Não há callbacks com efeito colateral |

O teste de atomicidade usa `instance_double(CategoryMatcher)` e stub de `CategoryMatcher.for`. Isso é aceitável: o stub só força a falha, e as asserções conferem o estado real no banco.

---

## Fix Plans

Nenhum. Os Fix 1 a 6 da rodada 0 foram cumpridos por `dc6dc48`.

Opcional e cosmético: atualizar o rodapé "Coverage" da rastreabilidade em `spec.md` para 24.

---

## Requirement Traceability Update

O Verifier não edita a spec. Este quadro é a atualização proposta.

| Requirement | Previous Status | New Status |
| ----------- | --------------- | ---------- |
| CATZ-01 | Implementing | ✅ Verified |
| CATZ-02 | Implementing | ✅ Verified |
| CATZ-03 | Implementing | ✅ Verified |
| CATZ-04 | Implementing | ✅ Verified |
| CATZ-05 | Implementing | ✅ Verified |
| CATZ-06 | Implementing | ✅ Verified |
| CATZ-07 | Implementing | ✅ Verified |
| CATZ-08 | Implementing | ✅ Verified |
| CATZ-09 | Implementing | ✅ Verified |
| CATZ-10 | Implementing | ✅ Verified |
| CATZ-11 | Implementing | ✅ Verified |
| CATZ-12 | Implementing | ✅ Verified |
| CATZ-13 | Implementing | ✅ Verified |
| CATZ-14 | Implementing | ✅ Verified |
| CATZ-15 | Implementing | ✅ Verified |
| CATZ-16 | Implementing | ✅ Verified |
| CATZ-17 | Implementing | ✅ Verified |
| CATZ-18 | Implementing | ✅ Verified |
| CATZ-19 | Implementing | ✅ Verified |
| CATZ-20 | Implementing | ✅ Verified |
| CATZ-21 | Implementing | ✅ Verified |
| CATZ-22 | Implementing | ✅ Verified |
| CATZ-23 | Implementing | ✅ Verified |
| CATZ-24 | Implementing | ✅ Verified |

---

## Lessons

A rodada 0 já registrou as lições desta feature: L-020 a L-024, a recorrência de L-017 (promovida a confirmed) e o `penalize` de L-007. Esta rodada é um PASS limpo, sem mutante sobrevivente, sem spec-precision gap e sem `SPEC_DEVIATION` novo. Por isso não registra nada, para não contar duas vezes os mesmos sinais.

---

## Summary

**Overall**: ✅ Ready

- **Spec-anchored check**: 24 de 24 ACs batem com o resultado da spec. Não há spec-precision gap em aberto.
- **Sensor**: 17 mutações injetadas nesta rodada, e as 17 morreram. Isso inclui os 5 sobreviventes da rodada 0.
- **Gate**: 288 passaram, 0 falharam.

**What works**:

- A fila, os filtros e o formato de data e valor, incluindo o negativo.
- As fronteiras de usuário na fila, no `create` e no `update` da regra (inclusive a categoria alheia) e em `edit`, `update` e `destroy` por `:id`.
- A regra que nunca sobrescreve, o padrão mais longo que vence e o casamento com espaços.
- A atomicidade da criação da regra.
- As mensagens exatas e os status 302 e 303, incluindo o fallback sem Turbo.

**Next steps**: marcar CATZ-01..24 como Verified na spec e seguir para a UAT interativa, porque a feature tem interface.
