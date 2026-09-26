# Layout Validation

**Verdict**: PASS

**Date**: 2026-09-25
**Spec**: `.specs/features/layout/spec.md`
**Diff range**: `85f0073..HEAD`. Commits da feature: 4b5da70, a2d1082, 63412a5, 4f6420a, 6ef115f, 3cc50c7, mais o fix f08e4b9. O commit 7622416 só adiciona seeds de desenvolvimento e ficou fora da análise.
**Verifier**: sub-agente independente (autor ≠ verificador), evidence-or-zero. Esta é a re-verificação da rodada 1 de 3.

---

## Resumo

O gate passa: 85 exemplos e 0 falhas, 59 arquivos sem ofensas no RuboCop e 0 avisos no Brakeman.

O commit f08e4b9 fecha as quatro lacunas da rodada 0:

- **Botões:** as asserções de request agora fixam `class == button_classes(variant)` para "Editar", "Apagar" e os dois "Nova conta".
- **Título padrão:** `page_title` ganhou um teste unitário com e sem título.
- **Campo:** a partial `_field` ganhou o marcador `data-component="field"`, e os testes o exigem em todo campo visível dos 6 formulários.

O sensor rodou 19 mutações num worktree temporário e matou todas:

- as 5 sobreviventes da rodada 0 (M12, M20, M21, M22 e M27);
- 4 originais repetidas (M01, M06, M11 e M13);
- 10 mutações novas.

Daniel aprovou a UAT visual em 2026-09-25 ("Aprovado o layout"). A aprovação cobre as capturas em 1280px e a checagem em iframe de 375px, com `scrollWidth == clientWidth == 375` nas 7 telas. Com isso ficam fechados o LAY-15 e as partes visuais do LAY-12, LAY-13, LAY-14 e LAY-17.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1 | ✅ Done | 4b5da70. No worktree limpo, sem `app/assets/builds`, o `rails_helper` compilou o CSS e a rodada de controle passou (70/0). |
| T2 | ✅ Done | a2d1082 |
| T3 | ✅ Done | 63412a5 |
| T4 | ✅ Done | 4f6420a |
| T5 | ✅ Done | 6ef115f |
| T6 | ✅ Done | 3cc50c7 |
| Fix 1–3 (rodada 0) | ✅ Done | f08e4b9 |

Nenhum item "Done when" ficou desmarcado no `tasks.md`.

---

## Spec-Anchored Acceptance Criteria

| ID | Critério | Resultado definido na spec | `file:line` + asserção | Resultado |
| -- | -------- | -------------------------- | ---------------------- | --------- |
| LAY-01 | Folha compilada do Tailwind em toda página HTML | `link[rel=stylesheet]` da folha `tailwind` | `spec/requests/layout_spec.rb:9`: `assert_select "link[rel=stylesheet][href*=?]", "/assets/tailwind-"`. Existe um layout único. | ✅ PASS |
| LAY-02 | Com sessão, o `nav` tem "Controle de Gastos" → `/`, "Contas" → `/accounts` e "Sair" | os 3 elementos dentro do `nav` | `spec/requests/layout_spec.rb:18-22`: `assert_select "nav" do … "a[href=?]", root_path, text: "Controle de Gastos"` / `accounts_path, text: "Contas"` / `"form[action=?] button", session_path, text: "Sair"` | ✅ PASS |
| LAY-03 | Sem sessão, não há `nav` | 0 `nav` | `spec/requests/layout_spec.rb:28`: `assert_select "nav", count: 0` | ✅ PASS (R06 morta) |
| LAY-04 | O link da seção atual tem `aria-current="page"` | `aria-current=page` em `/accounts` e `/accounts/new`, e nenhum fora da seção | `spec/requests/layout_spec.rb:37`: `assert_select "nav a[href=?][aria-current=page]", accounts_path`; `:46`: `assert_select "nav a[aria-current]", count: 0` | ✅ PASS (N08 morta) |
| LAY-05 | `flash[:notice]` aparece com `role="status"` | `[role=status]` com o texto | `spec/requests/layout_spec.rb:57`: `assert_select "[role=status]", text: "Conta criada"` | ✅ PASS (N09 morta) |
| LAY-06 | `flash[:alert]` aparece com `role="alert"` | `[role=alert]` com o texto | `spec/requests/layout_spec.rb:63`: `assert_select "[role=alert]", text: "E-mail ou senha inválidos"` | ✅ PASS |
| LAY-07 | O título padrão é "Controle de Gastos" e o sufixo é " · Controle de Gastos" | `"Controle de Gastos"` sem título próprio; `"Contas · Controle de Gastos"` com título | `spec/helpers/application_helper_spec.rb:6`: `expect(helper.page_title).to eq("Controle de Gastos")`; `:12`: `eq("Contas · Controle de Gastos")`; `spec/requests/layout_spec.rb:73`: `assert_select "title", text: "Contas · Controle de Gastos"` | ✅ PASS (M12 e R11 mortas) |
| LAY-08 | Todo campo tem `label[for]` igual ao `id` | `label.for == input.id` | `spec/helpers/components_helper_spec.rb:14`: `expect(field.at_css("label")["for"]).to eq(input["id"])`; `:51` para o select; `spec/requests/guest_pages_spec.rb:31` e `spec/requests/account_pages_spec.rb:51`: `expect(css_select("label[for='#{…["id"]}']")).to be_present` | ✅ PASS |
| LAY-09 | Um campo com erro tem `aria-invalid="true"` e `aria-describedby` | `aria-invalid="true"` e `aria-describedby="<atributo>_error"` | `spec/helpers/components_helper_spec.rb:25-26`: `expect(input["aria-invalid"]).to eq("true")`, `expect(input["aria-describedby"]).to eq("email_address_error")`; `spec/requests/guest_pages_spec.rb:44`; `spec/requests/account_pages_spec.rb:62` | ✅ PASS (R01 morta) |
| LAY-10 | A mensagem de erro tem o `id` `<atributo>_error` | `#email_address_error` com a mensagem, e nada sem erro | `spec/helpers/components_helper_spec.rb:27`: `expect(field.at_css("#email_address_error").text).to include("E-mail não pode ficar em branco")`; `:33-34`; `spec/requests/guest_pages_spec.rb:45`: `assert_select "#email_address_error", text: /E-mail já cadastrado/` | ✅ PASS |
| LAY-11 | Os 6 formulários usam o mesmo componente de campo, marcado com `data-component="field"` | todo campo visível dentro de `[data-component=field]` | `spec/requests/guest_pages_spec.rb:32`: `expect(css_select("[data-component=field] ##{input["id"]}")).to be_present` (login, cadastro, esqueci a senha, nova senha); `spec/requests/account_pages_spec.rb:52`: o mesmo para nova conta e editar conta | ✅ PASS (M27, N04, N05, N06, N07 e N10 mortas) |
| LAY-12 | As telas de visitante ficam dentro do cartão | `[data-component=card]` envolve o form nas 4 telas | `spec/requests/guest_pages_spec.rb:20`: `assert_select "[data-component=card] form", 1` (loop pelas 4 telas); `spec/helpers/components_helper_spec.rb:58-61`. Visual: UAT aprovada por Daniel em 2026-09-25. | ✅ PASS (R13 morta; visual verificado pela UAT aprovada por Daniel) |
| LAY-13 | A lista usa a tabela, e "Editar" e "Apagar" usam o componente de botão | `table`; `a.Editar` com `button_classes(:secondary)`; `button.Apagar` com `button_classes(:danger)` | `spec/requests/account_pages_spec.rb:26`: `assert_select "table tbody tr", 1`; `:27`: `assert_select "a[href=?][class=?]", edit_account_path(account), button_classes(:secondary), text: "Editar"`; `:28`: `assert_select "form[action=?] button[class=?]", account_path(account), button_classes(:danger), text: "Apagar"`. Visual: UAT aprovada. | ✅ PASS (M20, M21, N01, N02 e N03 mortas; visual verificado pela UAT aprovada por Daniel) |
| LAY-14 | Sem contas, aparece o estado vazio com "Nenhuma conta cadastrada" e o botão "Nova conta" | `[data-component=empty-state]` com o texto e o `a` com `button_classes(:primary)` | `spec/requests/account_pages_spec.rb:13-17`: `assert_select "[data-component=empty-state]" do … text: /Nenhuma conta cadastrada/ … "a[href=?][class=?]", new_account_path, button_classes(:primary), text: "Nova conta"`; `assert_select "table", count: 0`. Visual: UAT aprovada. | ✅ PASS (M22 morta; visual verificado pela UAT aprovada por Daniel) |
| LAY-15 | Nenhuma tela rola na horizontal em 375px | `scrollWidth == clientWidth` em 375px | Não há teste automático, como a spec prevê. A UAT aprovada por Daniel em 2026-09-25 mediu `scrollWidth == clientWidth == 375` em iframe nas 7 telas: `/accounts`, `/accounts/new`, `/accounts/2/edit`, `/session/new`, `/registration/new`, `/passwords/new` e `/passwords/:token/edit`. | ✅ PASS (verificado pela UAT aprovada por Daniel) |
| LAY-16 | Vários erros do mesmo campo aparecem todos na mesma mensagem | as 2 mensagens em `#name_error` | `spec/helpers/components_helper_spec.rb:44`: `expect(message).to include("primeiro erro").and include("segundo erro")` | ✅ PASS |
| LAY-17 | Um nome longo quebra na tabela sem rolagem em 375px | nome inteiro no `td`, classe de quebra e sem rolagem | `spec/requests/account_pages_spec.rb:39`: `assert_select "table td", text: long_name` (68 caracteres); `spec/helpers/components_helper_spec.rb:103`: `expect(table["class"]).to include("break-words")`. Quebra visual: UAT aprovada (nome de 70 caracteres em 375px). | ✅ PASS (visual verificado pela UAT aprovada por Daniel) |

**Status**: ✅ os 17 ACs estão cobertos. As 13 ACs estruturais têm `file:line`, e LAY-15 mais as partes visuais de LAY-12, 13, 14 e 17 foram verificadas pela UAT aprovada por Daniel.

### Precision gaps

- **LAY-11**: o gap da rodada 0 fechou. A spec agora nomeia o marcador `data-component="field"`, e os testes o exigem nos 6 formulários.
- **LAY-13 e LAY-14 ("componente de botão")**: o componente de botão não tem marcador. O teste o identifica pela classe exata `button_classes(variant)`, que é o único sinal que o componente deixa no HTML. Um `link_to` escrito à mão com a mesma classe renderiza um HTML idêntico. Esse é um mutante equivalente, não uma lacuna.
- **LAY-01 ("toda página")**: é afirmado numa página só. Isso é aceitável porque existe um único layout, `application.html.erb`.
- **Observação menor**: o Fix 3 pedia também que o `label` estivesse dentro de `[data-component=field]`, e os testes conferem só o campo. O efeito prático é nulo, porque a partial sempre renderiza o `label` junto do campo e o `label[for]` é conferido à parte. Não vira lacuna.

---

## Edge Cases

- [x] **Vários erros no mesmo campo**: todos aparecem em `#<atributo>_error` (`spec/helpers/components_helper_spec.rb:44`).
- [x] **Nome de conta longo (60+ caracteres)**: o nome aparece inteiro na célula (`spec/requests/account_pages_spec.rb:39`) e a tabela tem `break-words` (`spec/helpers/components_helper_spec.rb:103`). A quebra sem rolagem em 375px foi verificada pela UAT aprovada por Daniel.

---

## Gate Check

- **Gate command**: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"`
- **Result**:
  - RuboCop: 59 files inspected, no offenses detected.
  - Brakeman: 0 security warnings, 0 errors.
  - RSpec: **85 examples, 0 failures**, 0 pending.
- **Test count before feature** (`85f0073`): 56.
- **Test count after feature**: 85.
- **Delta**: +29, nenhum removido. São +27 da rodada 0 e +2 de `spec/helpers/application_helper_spec.rb`.
- **Skipped tests**: nenhum.
- **Integridade**:
  - `git diff 85f0073..HEAD -- spec/requests/{sessions,registrations,passwords,accounts}_spec.rb` volta vazio, então nenhum texto esperado pré-existente mudou.
  - O f08e4b9 só endureceu asserções (`[class=?]` e o marcador de campo). Nenhuma foi afrouxada.

---

## Discrimination Sensor

**Setup**: worktree temporário em `scratchpad/verify-wt`, criado a partir de HEAD f08e4b9.

**Por mutação**:
- aplicada por script, com checagem de que o padrão existia;
- roda `spec/helpers` + `spec/requests` (70 exemplos) no container `financial-control-web`, com o `docker run` da rede `financial-control_default`;
- é revertida com `git -C <wt> checkout -- .`.

**Controle** (sem mutação): 70/0.

**Isolamento**:
- depois da última reversão, o `git status --porcelain` do worktree voltou vazio;
- o worktree foi removido com `git worktree remove --force`;
- o `git status --porcelain` da árvore real bate com o baseline capturado no início.

| # | File:line | Mutação | Killed? |
| - | --------- | ------- | ------- |
| M12 | `app/helpers/application_helper.rb:8` | título padrão vira "Financial Control" | ✅ Killed (`application_helper_spec.rb:5`) |
| M20 | `app/views/accounts/index.html.erb:18` | "Editar" vira `link_to` puro | ✅ Killed (`account_pages_spec.rb:20`) |
| M21 | `app/views/accounts/index.html.erb:19-20` | "Apagar" vira `button_to` puro, com a mesma confirmação | ✅ Killed (`account_pages_spec.rb:20`) |
| M22 | `app/views/accounts/index.html.erb:28` | "Nova conta" do estado vazio vira `link_to` puro | ✅ Killed (`account_pages_spec.rb:10`) |
| M27 | `app/views/sessions/new.html.erb:7` | e-mail do login sem `field_tag` (`form.label` + `email_field`) | ✅ Killed (`guest_pages_spec.rb:24`) |
| R01 (= M01) | `app/views/components/_field.html.erb:9` | tira `invalid: true` do `aria` | ✅ Killed (3 exemplos: `components_helper_spec.rb:18`, `account_pages_spec.rb:57`, `guest_pages_spec.rb:37`) |
| R06 (= M06) | `app/views/layouts/application.html.erb:24` | `if authenticated?` → `if true` | ✅ Killed (`layout_spec.rb:25`) |
| R11 (= M11) | `app/helpers/application_helper.rb:6` | `page_title` sem o sufixo | ✅ Killed (`application_helper_spec.rb:9`, `layout_spec.rb:68`) |
| R13 (= M13) | `app/views/components/_card.html.erb:1` | cartão sem `data-component` | ✅ Killed (`components_helper_spec.rb:58`, `guest_pages_spec.rb:15`) |
| N01 | `app/views/accounts/index.html.erb:18` | "Editar" com a variante errada (`:primary`) | ✅ Killed (`account_pages_spec.rb:20`) |
| N02 | `app/views/accounts/index.html.erb:19` | "Apagar" com a variante errada (`:secondary`) | ✅ Killed (`account_pages_spec.rb:20`) |
| N03 | `app/views/accounts/index.html.erb:6` | "Nova conta" do topo (com contas) vira `link_to` puro | ✅ Killed (`account_pages_spec.rb:20`) |
| N04 | `app/views/passwords/new.html.erb:7` | e-mail do esqueci a senha sem `field_tag` | ✅ Killed (`guest_pages_spec.rb:24`) |
| N05 | `app/views/registrations/new.html.erb:9` | confirmação de senha do cadastro sem `field_tag` | ✅ Killed (`guest_pages_spec.rb:24`, `registrations_spec.rb:30`) |
| N06 | `app/views/accounts/_form.html.erb:5` | select de tipo sem `field_tag` | ✅ Killed (`account_pages_spec.rb:42`, `accounts_spec.rb:72`) |
| N07 | `app/views/components/_field.html.erb:12` | remove o marcador `data-component="field"` | ✅ Killed (`account_pages_spec.rb:42`, `guest_pages_spec.rb:24`) |
| N08 | `app/helpers/application_helper.rb:15` | `aria-current` vira `"true"` em vez de `"page"` | ✅ Killed (`layout_spec.rb:31`) |
| N09 | `app/views/layouts/application.html.erb:41` | aviso com `role="note"` | ✅ Killed (`layout_spec.rb:51`) |
| N10 | `app/views/passwords/edit.html.erb:7` | nova senha sem `field_tag` | ✅ Killed (`guest_pages_spec.rb:24`) |

**Sensor depth**: lightweight ampliado, com 19 mutações de comportamento: 5 alvos da rodada 0, 4 originais repetidas e 10 novas.
**Result**: 19/19 killed → **PASS ✅**

### Ranked gaps

Nenhum.

---

## Interactive UAT Results

O orquestrador rodou a UAT no Chrome, e Daniel a aprovou no chat em 2026-09-25 ("Aprovado o layout").

| # | Test | Result | Details |
| - | ---- | ------ | ------- |
| 1 | 7 telas em 1280px | ✅ Pass | capturas aprovadas por Daniel |
| 2 | 7 telas em 375px sem rolagem horizontal (LAY-15) | ✅ Pass | `scrollWidth == clientWidth == 375` em iframe nas 7 rotas; aprovado por Daniel |
| 3 | Nome de 70 caracteres quebra dentro da célula (LAY-17) | ✅ Pass | visto em 375px; aprovado por Daniel |
| 4 | Estado de erro de campo (LAY-09/10, visual) | ✅ Pass | incluído na aprovação |

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ O f08e4b9 muda uma linha de código de produção (o marcador) e o resto é teste. |
| Surgical changes | ✅ 5 arquivos, todos previstos nos Fix 1–3, mais a linha do LAY-11 na `spec.md`. |
| No scope creep | ✅ |
| Matches patterns | ✅ `data-component="field"` segue o padrão de `card` e `empty-state`. |
| Spec-anchored outcome check | ✅ os asserts batem com os valores da spec (classes exatas, título exato, marcador). |
| Per-layer Coverage Expectation met | ✅ `page_title` agora tem teste unitário. As requests cobrem com e sem sessão, com e sem erro, e o uso dos componentes. |
| Every test maps to a spec requirement | ✅ os 2 testes novos mapeiam para LAY-07. |
| Documented guidelines followed | ✅ `~/.claude/rules/principles.md`, `~/.claude/rules/cli.md`, `.specs/STATE.md` AD-009/AD-010 |

---

## Fix Plans

Nenhum.

---

## Requirement Traceability Update

Estas são as mudanças propostas para a tabela de traceability da `spec.md`. O Verifier não edita a `spec.md`.

| Requirement | Previous Status | New Status |
| ----------- | --------------- | ---------- |
| LAY-01 | Implementing | ✅ Verified |
| LAY-02 | Implementing | ✅ Verified |
| LAY-03 | Implementing | ✅ Verified |
| LAY-04 | Implementing | ✅ Verified |
| LAY-05 | Implementing | ✅ Verified |
| LAY-06 | Implementing | ✅ Verified |
| LAY-07 | Implementing (Needs Fix na rodada 0) | ✅ Verified |
| LAY-08 | Implementing | ✅ Verified |
| LAY-09 | Implementing | ✅ Verified |
| LAY-10 | Implementing | ✅ Verified |
| LAY-11 | Implementing (Needs Fix na rodada 0) | ✅ Verified |
| LAY-12 | Implementing | ✅ Verified (estrutural + UAT aprovada por Daniel) |
| LAY-13 | Implementing (Needs Fix na rodada 0) | ✅ Verified (estrutural + UAT aprovada por Daniel) |
| LAY-14 | Implementing (Needs Fix na rodada 0) | ✅ Verified (estrutural + UAT aprovada por Daniel) |
| LAY-15 | In Tasks | ✅ Verified (UAT aprovada por Daniel) |
| LAY-16 | Implementing | ✅ Verified |
| LAY-17 | Implementing | ✅ Verified (estrutural + UAT aprovada por Daniel) |

Os dois Success Criteria da spec também foram atendidos:
- a UAT visual das 7 telas em 1280px e 375px foi aprovada por Daniel;
- nenhum teste de authentication ou accounts mudou de texto esperado.

---

## Round History

| Rodada | Commit | Verdict | Sensor | Gate | Lacunas |
| ------ | ------ | ------- | ------ | ---- | ------- |
| 0 | 3cc50c7 | ❌ FAIL | 22/27 killed (M12, M20, M21, M22 e M27 sobreviveram) | 83/0 | G1–G4 (LAY-07, 11, 13 e 14) |
| 1 | f08e4b9 | ✅ PASS | 19/19 killed | 85/0 | nenhuma |

---

## Summary

**Overall**: ✅ Ready.

**Spec-anchored check**: 17/17 ACs batem com o resultado da spec. LAY-15 e as partes visuais de LAY-12, 13, 14 e 17 foram verificados pela UAT aprovada por Daniel. Não há spec-precision gap aberto.
**Sensor**: 19/19 mutações mortas.
**Gate**: 85 passed, 0 failed.

**Next steps**:
1. O orquestrador atualiza a traceability da `spec.md` com a tabela acima.
2. Os ✅ dos Goals e dos Success Criteria também vão para a `spec.md`.
