# Imports Validation

## Validation: imports - PASS

**Verdict**: PASS
**Date**: 2026-09-26
**Round**: rodada 2 de re-verificação (de no máximo 3). As rodadas 0 e 1 foram FAIL.
**Spec**: `.specs/features/imports/spec.md` (IMP-01..45), mais CAT-09 (`.specs/features/categories/spec.md`) e ACCT-10 (`.specs/features/accounts/spec.md`)
**Diff range**: `0c3f3da..c68ba84` (HEAD). São 20 commits. Desde a rodada 1 entrou só `c68ba84`, a correção em revisão. Ela toca apenas dois arquivos de teste: `spec/services/imports/process_spec.rb` (+14) e `spec/services/importers/nubank_card_spec.rb` (+8). Não há mudança em código de produção nem na spec.
**Verifier**: sub-agente independente (autor ≠ verificador), evidence-or-zero

As duas correções da rodada 1 funcionaram. As duas sobreviventes morreram, cada uma exatamente no exemplo novo que a cobre:

- **R1-11 (IMP-24).** Tirei a guarda `import.statement_due_on.present? &&` de `app/services/imports/process.rb:47`. O exemplo PS`:69` falhou, e só ele. Esse exemplo roda o `Imports::Process` real duas vezes sobre o mesmo CSV, na mesma conta, e é o Independent Test da história "Nada contado duas vezes".
- **R1-05 (IMP-21).** Troquei `date > due_on` por `date >= due_on` em `app/services/importers/nubank_card.rb:59`. O exemplo NCA`:37` falhou, e só ele. Esse exemplo põe uma linha "09 JAN" numa fatura com vencimento em 09 JAN 2026.

Também rodei uma amostra nova de 18 mutações, espalhada por parsers, `Format`, `Result`, `Process`, matcher, model, controller e views. Quatro delas repetem famílias de mutação que já tinham morrido na rodada 1 (R1-07, R1-10, R1-18 e R1-24). As 18 morreram. O gate está verde, com 238 exemplos.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1..T16 | ✅ Done | Não mudaram desde a rodada 1 |
| Fix 1 (rodada 0) | ✅ Done | `86559a0`, confirmado na rodada 1 |
| Fix A (rodada 1) | ✅ Done | `c68ba84`: PS`:69-81` roda um CSV reimportado |
| Fix B (rodada 1) | ✅ Done | `c68ba84`: NCA`:37-43` cobre a data igual ao vencimento |

---

## Gate Check

- **Gate command**: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"`
- **Exit code**: 0
- **RuboCop**: 107 files inspected, no offenses detected
- **Brakeman**: Errors: 0, Security Warnings: 0
- **RSpec**: 238 examples, 0 failures, como os 238 esperados
- **Test count na rodada 1**: 236. **Agora**: 238, delta +2, que são os dois exemplos de `c68ba84`
- **Test integrity**: `c68ba84` só acrescenta linhas. Não remove nem enfraquece nenhuma asserção.
- **Skipped tests**: nenhum
- **Failures**: nenhuma

---

## Spec-Anchored Acceptance Criteria

Siglas dos arquivos de teste:

- IS: `spec/models/import_spec.rb`
- TS: `spec/models/transaction_spec.rb`
- JS: `spec/jobs/import_job_spec.rb`
- PS: `spec/services/imports/process_spec.rb`
- RS: `spec/requests/imports_spec.rb`
- NCH: `spec/services/importers/nubank_checking_spec.rb`
- NCA: `spec/services/importers/nubank_card_spec.rb`
- XP: `spec/services/importers/xp_card_spec.rb`
- FS: `spec/services/importers/format_spec.rb`
- CM: `spec/services/category_matcher_spec.rb`
- PT: `spec/services/pdf_text_spec.rb`

`c68ba84` inseriu 14 linhas em PS, a partir da `:69`, e 8 linhas em NCA, a partir da `:37`. Por isso as citações de PS e NCA daí em diante andaram em relação à rodada 1: +14 em PS e +8 em NCA. Os outros arquivos de teste não mudaram. Os pontos de morte do sensor desta rodada batem com as linhas citadas: PS`:50`, `:69`, `:120`, `:155`, `:177`, `:244` e `:270`, e NCA`:37`, `:45` e `:53`.

### P1: Enviar arquivo

| ID | Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| -- | --------- | -------------------- | ----------------------- | ------ |
| IMP-01 | usuário sem `Account` abre `/imports/new` | "Cadastre uma conta antes de importar" com link para `/accounts/new`, sem formulário | RS`:103-107`: `[data-component=empty-state]` com o texto e `a[href=?]`, `new_account_path`; `form[action=?]` e `input[type=file]` com `count: 0` | ✅ PASS |
| IMP-02 | `POST` com conta própria e `.csv`/`.pdf` até 5 MB | `Import` `pending` com arquivo, job enfileirado, 302 para `/imports/:id` | RS`:232-240`: `have_enqueued_job(ImportJob).exactly(:once)`, `eq([ owner_account, "pending" ])`, `file.download`, `:found`, `redirect_to(import_path(import))` | ✅ PASS |
| IMP-03 | extensão inválida | 422, "Envie um arquivo .csv ou .pdf", sem `Import` | RS`:244-248`: `eq(0)`, `:unprocessable_content`, `#file_error` com o texto. IS`:12` | ✅ PASS |
| IMP-04 | acima de 5 MB | 422, "Arquivo maior que 5 MB", sem `Import` | RS`:252-258`. Fronteira: IS`:15-24` | ✅ PASS (R2-08 morto em IS`:15`) |
| IMP-05 | nenhum arquivo | 422 com "Selecione um arquivo", sem `Import` | RS`:262-266`: `#file_error` com `text: "Selecione um arquivo"` | ✅ PASS |
| IMP-06 | `account_id` de outro usuário | 404, sem `Import` | RS`:273-276`: `eq(0)`, `:not_found` | ✅ PASS (R2-10 morto em RS`:270`) |
| IMP-07 | job começa um `pending` | `processing` | PS`:31-39`: `statuses_while_reading` `eq([ "processing" ])` | ✅ PASS |
| IMP-08 | status muda | Turbo Stream que atualiza status, contagens e mensagem | PS`:208-228`: `replace` de `import_<id>` com `%w[processing completed]` e `%w[processing failed]`. RS`:150-152` e `:162` | ✅ PASS |

### P1: Tudo ou nada

| ID | Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| -- | --------- | -------------------- | ----------------------- | ------ |
| IMP-09 | tudo gravado | `completed` com as contagens | PS`:40-46`: `be_completed`, `imported_count` `eq(3)`. JS`:13-14` | ✅ PASS |
| IMP-10 | arquivo não reconhecido | `failed`, "Arquivo não reconhecido como <rótulo>", zero transações | PS`:233-241`: `eq("Arquivo não reconhecido como Cartão Nubank")`, `Transaction.count` `eq(0)`. NCH`:70-72`, NCA`:71-73`, XP`:67-79`, PT`:11` | ✅ PASS |
| IMP-11 | linha ilegível | `failed`, "Linha <n> não pôde ser lida: <trecho>", zero transações | PS`:244-254`: `eq("Linha 4 não pôde ser lida: #{text[0, 77]}...")`. NCH`:75-94` | ✅ PASS (R2-17 morto em PS`:244`) |
| IMP-12 | erro inesperado | `failed`, "Erro inesperado ao processar o arquivo", log com id e classe | PS`:257-267`: `have_received(:error).with("[Import #{import.id}] RuntimeError: ...")` | ✅ PASS |
| IMP-13 | `failed` sem transações | nunca mantém `Transaction` | PS`:270-283`: `eq(3)` antes do erro, `Transaction.count` `eq(0)` depois | ✅ PASS (R2-15 morto em PS`:270`) |
| IMP-14 | transições | só `pending → processing`, `processing → completed`, `processing → failed` | Permitidas: IS`:36-56`. Proibidas: IS`:84-105`, 9 exemplos com `raise_error(Import::InvalidTransition)` e status inalterado | ✅ PASS |

### P1: Convenção de valor e mês de referência

| ID | Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| -- | --------- | -------------------- | ----------------------- | ------ |
| IMP-15 | `Valor` com ponto decimal | centavos com o mesmo sinal | FS`:6-12`: `eq(-6500)`, `eq(120050)`. NCH`:20` e `:28` | ✅ PASS |
| IMP-16 | compra ou IOF | negativo | NCA`:14-22`, XP`:15-25` e `:30` | ✅ PASS |
| IMP-17 | estorno, crédito, pagamento | positivo | NCA`:22`: `31000`. XP`:19-20` e `:31` | ✅ PASS |
| IMP-18 | conta corrente ou à vista | dia 1 de `occurred_on` | FS`:33-45`, NCH`:14-42`, XP`:17` | ✅ PASS |
| IMP-19 | `Parcela <n>/<m>` | dia 1 de `statement_due_on` | FS`:47-55`, XP`:34-38` | ✅ PASS (R2-06 morto em FS`:47` e XP`:34`) |
| IMP-20 | `occurred_on` | a data impressa | XP`:37`: `eq(Date.new(2025, 11, 20))`. PS`:42-46` | ✅ PASS (R2-16 morto em XP`:14`) |
| IMP-21 | PDF Nubank sem ano | ano do vencimento, ou o anterior só se a data for posterior ao vencimento | NCA`:30-35`: datas anteriores ao vencimento, uma virando o ano (`Date.new(2025, 12, 15)`) e outra no mesmo ano (`Date.new(2026, 1, 2)`). **Novo:** NCA`:37-43`, com "09 JAN" numa fatura de vencimento 09 JAN 2026, assere `occurred_on` `eq(Date.new(2026, 1, 9))` | ✅ PASS (R1-05 morto em NCA`:37`) |
| IMP-22 | `statement_due_on` | vencimento impresso | NCA`:26-27`, XP`:41-42`, PS`:87` | ✅ PASS |
| IMP-23 | `description` | exatamente como no arquivo | NCH`:14-42`, NCA`:15-22`, XP`:15-25`, PS`:42-46` | ✅ PASS |

### P1: Nada contado duas vezes

| ID | Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| -- | --------- | -------------------- | ----------------------- | ------ |
| IMP-24 | `Identificador` já existente na mesma conta | ignora e conta em `skipped_count` | PS`:50-66`: `eq(2)`/`eq(2)`. **Novo:** PS`:69-81` roda o `Process` real duas vezes no mesmo CSV. A segunda importação fica `be_completed`, com `[ imported_count, skipped_count ]` `eq([ 0, 4 ])`, `second.transactions` `be_empty` e `account.transactions.count` `eq(3)` | ✅ PASS (R1-11 morto em PS`:69`; R2-01 morto em PS`:50` e `:69`) |
| IMP-25 | CSV termina | "<i> importadas, <s> já existentes" | RS`:162`: `text: "3 importadas, 1 já existentes"` | ✅ PASS |
| IMP-26 | `Identificador` só em outra conta | importa normalmente | PS`:62-66` | ✅ PASS |
| IMP-27 | fatura `completed` com o mesmo vencimento | `failed`, "Fatura com vencimento em dd/mm/aaaa já importada" | PS`:144-153`: `eq("Fatura com vencimento em 09/09/2026 já importada")` | ✅ PASS |
| IMP-28 | anterior `failed` ou apagado | aceita | PS`:155-175` | ✅ PASS (R2-02 morto em PS`:155`) |
| IMP-29 | linhas idênticas | grava as duas | PS`:93-104`, NCA`:19-20` | ✅ PASS |
| IMP-30 | concorrência | no máximo um `completed` | PS`:177-198` | ✅ PASS (R2-15 morto em PS`:177`) |

### P1: Categorizar por regra

| ID | Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| -- | --------- | -------------------- | ----------------------- | ------ |
| IMP-31 | `pattern` contido, sem diferenciar maiúsculas | categoria e `category_source` `rule` | PS`:106-117`, CM`:17-20` e `:52-57` | ✅ PASS (R2-14 morto em CM`:17`) |
| IMP-32 | várias regras casam | a de `pattern` mais longo; no empate, a criada primeiro | CM`:31-36` e `:39-43` | ✅ PASS |
| IMP-33 | nenhuma regra casa | `category_id` e `category_source` nulos | PS`:116-117`: `eq([ [ nil, nil ], [ nil, nil ] ])`. CM`:46-49` | ✅ PASS |
| IMP-34 | regras aplicadas na mesma transação de banco | estrutural | `app/services/imports/process.rb:32-40`. O rollback é provado em PS`:270-283` | ✅ PASS |

### P2: Conferência do total

| ID | Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| -- | --------- | -------------------- | ----------------------- | ------ |
| IMP-35 | compara o total impresso com a soma | Nubank sem IOF; XP soma das despesas | NCA`:45-57`, XP`:52-64` | ✅ PASS (R2-03 morto em NCA`:45`; R2-05 morto em XP`:52`) |
| IMP-36 | soma diverge | `completed`, `total_mismatch_cents`, "Diferença de R$ X ..." | PS`:120-128`: `eq(1234)`. RS`:194`: `text: "Diferença de R$ 12,34 entre o total da fatura e as linhas importadas"` | ✅ PASS (R2-04 morto em PS`:120`, NCA`:53` e XP`:60`; ⚠️ ver precisão 1) |
| IMP-37 | soma igual | nulo, sem aviso | PS`:130-138`. RS`:197-203`: `not_to include("Diferença de")` | ✅ PASS (R2-13 morto em RS`:197`) |

### P1: Listar e desfazer

| ID | Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| -- | --------- | -------------------- | ----------------------- | ------ |
| IMP-38 | `/imports` | só os do usuário, do mais recente ao mais antigo, com conta, data, status e contagens | RS`:11-30`: `rows` `eq([ [ "XP", "20/09/2026 21:30", "Falhou", "0", "0" ], [ "Nubank", "01/09/2026 08:05", "Concluído", "3", "1" ] ])` | ✅ PASS (R2-09 morto em RS`:11`) |
| IMP-39 | apagar `completed`/`failed` | apaga tudo e redireciona 303 para `/imports` | RS`:51-68`: `:see_other`, `redirect_to(imports_path)`, blob e arquivo inexistentes | ✅ PASS (R2-18 morto em IS`:109` e RS`:51`) |
| IMP-40 | apagar `pending`/`processing` | 303 para `/imports/:id` com "Aguarde o processamento terminar", nada apagado | RS`:76-81`: `not_change` em `Import` e `Transaction`, `:see_other`, `redirect_to(import_path(import))`, `flash[:alert]` com o texto, `be_attached` | ✅ PASS (R2-12 morto em RS`:71`) |
| IMP-41 | `:id` de outro usuário | 404 | show: RS`:205-213`. destroy: RS`:85-93` | ✅ PASS (R2-11 morto em RS`:85` e `:205`) |

### Edge Cases

| ID | Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| -- | --------- | -------------------- | ----------------------- | ------ |
| IMP-42 | CSV só com cabeçalho | `completed`, 0/0 | PS`:83-91`: `eq([ 0, 0 ])` | ✅ PASS |
| IMP-43 | cabeçalho diferente | não reconhecido | NCH`:64-67` | ✅ PASS (R2-07 morto em NCH`:64`) |
| IMP-44 | PDF sem vencimento | não reconhecido | NCA`:60-62`, XP`:71-76` | ✅ PASS |
| IMP-45 | `Identificador` repetido no CSV | grava o primeiro e conta os outros | PS`:50-66` (fixture `spec/fixtures/files/nubank_checking.csv:3-4`) | ✅ PASS |

### Itens de outras slices

| ID | Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| -- | --------- | -------------------- | ----------------------- | ------ |
| CAT-09 | apagar `Category` com transações | `category_id` e `category_source` nulos | `spec/requests/categories_spec.rb:168-182`: `eq("category_id" => nil, "category_source" => nil)` | ✅ PASS (sem mudança) |
| ACCT-10 | `DELETE /accounts/:id` | apaga `Account`, `Import`s e `Transaction`s, 303 | TS`:17-31`. `spec/requests/accounts_spec.rb:144-148` | ✅ PASS (sem mudança) |

**Status**: ✅ Os 47 critérios discriminam. Restam 2 spec-precision gaps Minor, que não bloqueiam.

---

## Spec-Precision Gaps

1. **IMP-36: exibição de uma diferença negativa (Minor, decisão do Daniel).** `total_mismatch_cents` é `impresso − interpretado` (`app/services/importers/result.rb:6`). Por isso fica negativo quando o importador lê mais compras do que a fatura cobra. A spec mostra só "R$ X" e não diz se o negativo aparece como "-R$ 12,34", como "R$ -12,34" ou em valor absoluto. Só o caso positivo tem teste (RS`:194`). Não bloqueia.
2. **Regex de linha do XP recusa descrição com espaço duplo (Minor, fail-safe).** `app/services/importers/xp_card.rb:6` exige palavras separadas por um único espaço. Uma descrição impressa com dois espaços seguidos vira `UnreadableLine`, e a importação termina `failed` com zero transações, sem gravar dado errado. A spec não diz nada sobre espaçamento interno da descrição. Não bloqueia.

---

## Discrimination Sensor

**Método.**

- `git status --porcelain` da árvore real antes: ` M .specs/LESSONS.md`, ` M .specs/lessons.json` e `?? .specs/features/imports/validation.md`.
- As mutações rodaram num `git worktree` temporário em `c68ba84`, via `docker run` contra o banco de teste. Cada mutação rodou só os arquivos de spec que cobrem o código mutado.
- Sem mutação, a suíte inteira no worktree deu 238 exemplos e 0 falhas.
- Cada mutação foi uma troca exata de texto, com a verificação de que o trecho original aparecia uma vez só. Entre uma mutação e outra, o worktree voltou com `git checkout -- .`. No fim, estava limpo e foi removido com `git worktree remove --force`.
- `git status --porcelain` da árvore real depois: idêntico ao de antes.

| # | File:line | Mutação | Killed? | Morto por |
| - | --------- | ------- | ------- | --------- |
| R1-11 | `app/services/imports/process.rb:47` | guarda `import.statement_due_on.present? &&` removida | ✅ | PS`:69` (só ele) |
| R1-05 | `app/services/importers/nubank_card.rb:59` | `date > due_on` → `date >= due_on` | ✅ | NCA`:37` (só ele) |
| R2-01 | `app/services/imports/process.rb:39` | `skipped: rows.size - inserted.length` → `skipped: 0` | ✅ | PS`:50`, PS`:69` |
| R2-02 | `app/services/imports/process.rb:48` | `imports.completed.exists?` → `imports.where.not(id: import.id).exists?` (um `failed` anterior passa a bloquear) | ✅ | PS`:155` |
| R2-03 | `app/services/importers/nubank_card.rb:67` | IOF passa a entrar na soma das compras (repete a família do R1-24) | ✅ | NCA`:45`, NCA`:53` |
| R2-04 | `app/services/importers/result.rb:6` | `impresso − interpretado` → `interpretado − impresso` | ✅ | NCA`:53`, XP`:60`, PS`:120` |
| R2-05 | `app/services/importers/xp_card.rb:64` | soma das despesas inclui créditos | ✅ | XP`:52`, XP`:60` |
| R2-06 | `app/services/importers/format.rb:3` | `INSTALLMENT` sem a flag `i` | ✅ | FS`:47`, XP`:14`, XP`:34` |
| R2-07 | `app/services/importers/nubank_checking.rb:14` | cabeçalho aceito se houver qualquer coluna | ✅ | NCH`:64` |
| R2-08 | `app/models/import.rb:55` | `byte_size > MAX_FILE_SIZE` → `>=` | ✅ | IS`:15` |
| R2-09 | `app/models/import.rb:14` | `newest_first` em ordem ascendente | ✅ | RS`:11` |
| R2-10 | `app/controllers/imports_controller.rb:14` | `Current.user.accounts.find` → `Account.find` | ✅ | RS`:270` |
| R2-11 | `app/controllers/imports_controller.rb:40` | `Current.user.imports.find` → `Import.find` | ✅ | RS`:85`, RS`:205` |
| R2-12 | `app/controllers/imports_controller.rb:30` | `if @import.deletable?` → `if true` | ✅ | RS`:71` |
| R2-13 | `app/views/imports/_import.html.erb:12` | aviso de diferença sempre visível | ✅ | RS`:166`, `:178`, `:197` |
| R2-14 | `app/services/category_matcher.rb:9` | descrição sem `downcase` | ✅ | CM`:17`, `:23`, `:31` e mais 2 |
| R2-15 | `app/services/imports/process.rb:32` | `ActiveRecord::Base.transaction` removido | ✅ | PS`:177`, PS`:270` |
| R2-16 | `app/services/importers/xp_card.rb:49` | data XP lida como `%m/%d/%y` (repete o R1-07) | ✅ | XP`:14`, `:27`, `:34` e mais 6 |
| R2-17 | `app/services/imports/process.rb:25` | `truncate(80)` → `truncate(79)` (repete o R1-10) | ✅ | PS`:244` |
| R2-18 | `app/models/import.rb:19` | `deletable?` só para `completed` (repete o R1-18) | ✅ | IS`:109`, RS`:51` |

**Sensor depth**: P0-full, re-verificação. As 2 sobreviventes da rodada 1 rodaram de novo, mais 18 mutações de amostra (4 delas repetem famílias já mortas antes). A amostra cobre parsers (Nubank corrente, Nubank cartão, XP), `Format`, `Result`, `Process`, matcher, model, controller e views.
**Result**: 20 mutações, 20 mortas e 0 sobreviventes. **PASS ✅**

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ `c68ba84` não toca código de produção |
| Surgical changes | ✅ Só 2 exemplos novos, em 2 arquivos de teste |
| No scope creep | ✅ |
| Matches patterns | ✅ Seguem o estilo vizinho: `import_with`, `described_class.new(...).call` e `text.sub` sobre o fixture |
| Spec-anchored outcome check | ✅ IMP-24 assere `[0, 4]` e `completed`, como no Independent Test. IMP-21 assere a data exata |
| Per-layer Coverage Expectation met | ✅ Os dois buracos da rodada 1 estão fechados |
| Every test maps to a spec requirement | ✅ PS`:69` → IMP-24. NCA`:37` → IMP-21 |
| Documented guidelines followed | ✅ `~/.claude/rules/principles.md`; RSpec + FactoryBot (exceções da memória do projeto) |

---

## Edge Cases

- [x] CSV só com cabeçalho (IMP-42)
- [x] Cabeçalho diferente (IMP-43)
- [x] PDF sem vencimento (IMP-44)
- [x] `Identificador` repetido no mesmo CSV (IMP-45)
- [x] Mesmo CSV reimportado numa conta com `Import` `completed` (IMP-24, novo)
- [x] Linha do PDF Nubank datada no próprio vencimento (IMP-21, novo)

---

## Ranked Gaps

Não há gap bloqueante.

1. **IMP-36: exibição de uma diferença negativa não especificada (Minor, spec).** Fica para decisão do Daniel.
2. **Regex XP recusa descrição com espaço duplo (Minor, fail-safe).** Está em `app/services/importers/xp_card.rb:6`. O risco é recusar uma fatura válida, nunca gravar dado errado.

---

## Requirement Traceability Update

| Requirement | Previous Status | New Status |
| ----------- | --------------- | ---------- |
| IMP-01 .. IMP-20 | ✅ Verified | ✅ Verified |
| IMP-21 | ❌ Needs Fix | ✅ Verified (R1-05 morto) |
| IMP-22 .. IMP-23 | ✅ Verified | ✅ Verified |
| IMP-24 | ❌ Needs Fix | ✅ Verified (R1-11 morto) |
| IMP-25 .. IMP-45 | ✅ Verified | ✅ Verified (IMP-36 com precisão pendente, Minor) |
| CAT-09 | ✅ Verified | ✅ Verified |
| ACCT-10 | ✅ Verified | ✅ Verified |

A tabela de traceability em `spec.md` ainda marca todos os IDs como `Implementing`. Não editei a spec porque o pedido proíbe. O orquestrador aplica esta tabela.

---

## Round History

| Rodada | Commit | Veredito | Sensor | Gate | Gaps bloqueantes |
| ------ | ------ | -------- | ------ | ---- | ---------------- |
| 0 | `4aabb9c` | FAIL | 59/65 mortas (2 equivalentes, 4 sobreviventes: M42-M45) | 227 / 0 falhas | IMP-14 |
| 1 | `86559a0` | FAIL | 26/28 mortas (2 sobreviventes: R1-05, R1-11) | 236 / 0 falhas | IMP-24 (Major), IMP-21 (Minor) |
| 2 | `c68ba84` | PASS | 20/20 mortas | 238 / 0 falhas | nenhum |

---

## Summary

**Overall**: ✅ Ready

**Spec-anchored check**: os 47 critérios discriminam. Há 2 spec-precision gaps Minor, que não bloqueiam (IMP-36 negativo e espaço duplo no XP).
**Sensor**: 20 mutações, 20 mortas, 0 sobreviventes.
**Gate**: 238 passaram, 0 falharam, 0 pulados. RuboCop e Brakeman limpos.

**What works**: as duas sobreviventes da rodada 1 morreram, cada uma no exemplo novo que a cobre. Na amostra nova, as 18 mutações morreram. Ela cobriu os três parsers, `Format`, `Result`, `Process`, matcher, model, controller e views.

**Next steps**: o orquestrador atualiza a traceability em `spec.md`. O Daniel decide como exibir uma diferença negativa no IMP-36.
