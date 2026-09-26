# Authentication Validation

## Validation: authentication - PASS

**Verdict**: PASS
**Date**: 2026-09-25
**Round**: re-verificação 2 de 3
**Spec**: `.specs/features/authentication/spec.md`
**Diff range**: `109a03d..HEAD` (HEAD `66af7d2`; commits `858abbc`..`66af7d2`; superfície: `git diff 109a03d..HEAD -- app config spec`)
**Verifier**: sub-agente independente (autor ≠ verificador), evidence-or-zero

O gate de build está verde (31 exemplos, 0 falhas; RuboCop e Brakeman limpos). O commit `66af7d2` só acrescenta o teste `spec/requests/sessions_spec.rb:49`, que faz uma tentativa com credenciais válidas em `3.minutes - 1.second` e espera a recusa. Esse teste mata o N11 (`within: 1.minute`) e também uma janela de 2 minutos. O M5 (`within: 30.minutes`) continua morrendo, agora pelo `sessions_spec.rb:63`. A janela do AUTH-10 está presa pelos dois lados.

Nesta rodada rodei 13 mutações. Morreram as 12 que quebram um comportamento definido no spec, entre elas os antigos sobreviventes M21, M26 e M16. Um mutante sobreviveu, R2-8: `PATCH /passwords/:token` deixa de conferir a confirmação. Não há AC para ele. O AUTH-13 só define o caso com senhas iguais, e o spec não diz o que acontece quando elas diferem. Por isso o R2-8 fica registrado como spec-precision gap (item 5), e não como teste fraco. Ele não reprova a feature, mas o spec deveria decidir esse caso antes que ele vire comportamento de fato.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1 | ✅ Done | Infraestrutura; sem teste (matriz: none) |
| T2 | ✅ Done | Esqueleto Rails; gate de build verde |
| T3 | ✅ Done | RSpec + FactoryBot (`spec/support/factory_bot.rb:2`) |
| T4 | ✅ Done | pt-BR; as mensagens em português são conferidas pelos testes |
| T5 | ✅ Done | Sessão: `spec/requests/sessions_spec.rb` (8 exemplos) |
| T6 | ✅ Done | Validações: `spec/models/user_spec.rb` (8 exemplos) |
| T7 | ✅ Done | Cadastro: `spec/requests/registrations_spec.rb` (8 exemplos) |
| T8 | ✅ Done | Redefinição: `spec/requests/passwords_spec.rb` (6 exemplos) |

O commit `66af7d2` só mexe em `spec/requests/sessions_spec.rb` (+14 linhas) e fecha o Fix 1 da rodada 1. Nenhum código de produção mudou desde a rodada 1.

---

## Gate Check

- **Gate command**: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"`
- **Exit code**: 0
- **RuboCop**: 47 arquivos, 0 ofensas
- **Brakeman**: 0 security warnings, 0 errors
- **RSpec**: 31 examples, 0 failures, 0 pending
- **Test count antes da feature**: 0 (T3: "0 examples")
- **Test count na rodada 1**: 30
- **Test count agora**: 31
- **Delta**: +1 (`spec/requests/sessions_spec.rb:49`). Nenhum teste foi removido e nenhuma asserção ficou mais fraca. O diff de `66af7d2` só acrescenta linhas.
- **Skipped tests**: nenhum
- **Failures**: nenhuma

---

## Spec-Anchored Acceptance Criteria

| ID | Criterion (WHEN X THEN Y) | Spec-defined outcome | `file:line` + assertion | Result |
| -- | ------------------------- | -------------------- | ----------------------- | ------ |
| AUTH-01 | POST /registration válido | cria `User` + sessão, 302 para `/accounts/new` | `spec/requests/registrations_spec.rb:13` `change(User, :count).by(1).and change(Session, :count).by(1)`; `:15` `have_http_status(:found)`; `:16` `redirect_to("/accounts/new")`; `:17` `Session.last.user` é o usuário criado; `:18` `cookies[:session_id]` presente | ✅ PASS |
| AUTH-02 | e-mail já cadastrado após strip+downcase | 422, "E-mail já cadastrado" no campo e-mail, sem `User` | `spec/requests/registrations_spec.rb:24` `register(email_address: " Fulano@Example.com ")` `not_to change(User, :count)`; `:26` `have_http_status(:unprocessable_content)`; `:27` `assert_select "#email_address_error", text: /E-mail já cadastrado/`; model `spec/models/user_spec.rb:9-11` | ✅ PASS |
| AUTH-03 | confirmação diferente | 422, erro no campo de confirmação, sem `User` | `spec/requests/registrations_spec.rb:31` `not_to change(User, :count)`; `:33` 422; `:34` `assert_select "#password_confirmation_error"`; `spec/models/user_spec.rb:27`, `:33` | ✅ PASS |
| AUTH-04 | senha < 8 caracteres | 422, erro no campo senha, sem `User` | `spec/requests/registrations_spec.rb:38` 7 caracteres, `not_to change(User, :count)`; `:40` 422; `:41` `assert_select "#password_error"`; limite exato em `spec/models/user_spec.rb:37-38` (7 inválido, 8 válido) | ✅ PASS (ver precisão 4) |
| AUTH-05 | e-mail vazio ou sem formato | 422, erro no campo e-mail, sem `User` | `spec/requests/registrations_spec.rb:54-57` ("sem-arroba") e `:61-64` (vazio): `not_to change(User, :count)`, 422, `assert_select "#email_address_error"`; `spec/models/user_spec.rb:15`, `:19` | ✅ PASS |
| AUTH-06 | POST /session correto | abre sessão, 302 para `root_path` | `spec/requests/sessions_spec.rb:12` `change(Session, :count).by(1)`; `:14` `have_http_status(:found)`; `:15` `redirect_to(root_url)`; `:16` `Session.last.user == user`; `:17` cookie presente | ✅ PASS |
| AUTH-07 | e-mail inexistente ou senha errada | 422, mesma mensagem "E-mail ou senha inválidos" nos dois casos, sem sessão | `spec/requests/sessions_spec.rb:28` `not_to change(Session, :count)` nos dois casos; `:29` 422; `:33` `expect(bodies).to all(include("E-mail ou senha inválidos"))`; `:34` cookie ausente | ✅ PASS |
| AUTH-08 | DELETE /session | apaga a sessão, 303 para `/session/new` (Assumptions) | `spec/requests/sessions_spec.rb:90` `change(Session, :count).by(-1)`; `:92` `have_http_status(:see_other)`; `:93` `redirect_to(new_session_path)` | ✅ PASS |
| AUTH-09 | visitante sem sessão em rota autenticada | 302 para `/session/new`, sem ler dado | `spec/requests/sessions_spec.rb:99` `not_to change(Session, :count)`; `:101` `have_http_status(:found)`; `:102` `redirect_to(new_session_path)`; `:103` sessão alheia intacta | ✅ PASS (ver precisão 1) |
| AUTH-10 | > 10 POST /session em 3 min | recusa e redireciona para `/session/new` com "Tente novamente mais tarde." | contagem: `spec/requests/sessions_spec.rb:39` 10 tentativas; `:41-43` 11ª com credenciais válidas `not_to change(Session, :count)`; `:45` `redirect_to(new_session_path)`; `:46` `flash[:alert] == "Tente novamente mais tarde."`. Duração da janela: `:53` `travel 3.minutes - 1.second`; `:54-56` login válido `not_to change(Session, :count)`; `:59` `redirect_to(new_session_path)`; `:60` `flash[:alert] == "Tente novamente mais tarde."`. Fim da janela: `:67` `travel 3.minutes + 1.second`; `:68-70` `change(Session, :count).by(1)` | ✅ PASS (ver precisão 2 e 3) |
| AUTH-11 | POST /passwords com qualquer e-mail | redirect `/session/new` com o mesmo aviso, exista ou não | `spec/requests/passwords_spec.rb:14`/`:18` `redirect_to(new_session_path)`; `:15`/`:19` `flash[:notice] == "Se o e-mail estiver cadastrado, você receberá as instruções"` | ✅ PASS (ver precisão 2) |
| AUTH-12 | e-mail pertence a `User` | enfileira e-mail com link `/passwords/:token/edit` | `spec/requests/passwords_spec.rb:27` `have_enqueued_mail(PasswordsMailer, :reset).with(user)`; `:31` extrai `%r{/passwords/[^/\s]+/edit}`; `:33` destinatário; `:34-36` link presente e `GET` 200; caso negativo, com um usuário na tabela: `:40-44` `not_to have_enqueued_mail` | ✅ PASS |
| AUTH-13 | PATCH /passwords/:token válido, senhas iguais | troca a senha, redirect `/session/new` com "Senha redefinida" | `spec/requests/passwords_spec.rb:53` `redirect_to(new_session_path)`; `:54` `flash[:notice] == "Senha redefinida"`; `:55` `user.reload.authenticate("senha-nova-123")` | ✅ PASS (ver precisão 2 e 5) |
| AUTH-14 | token expirado ou inválido | redirect `/passwords/new` com "Link de redefinição inválido ou expirado", senha inalterada | token adulterado: `spec/requests/passwords_spec.rb:62-64`; token expirado (`travel 16.minutes`, `:70`): `:74` `redirect_to(new_password_path)`, `:75` `flash[:alert] == "Link de redefinição inválido ou expirado"`, `:76` `authenticate("senha-antiga")` | ✅ PASS (ver precisão 2) |
| AUTH-15 | senha > 72 bytes | 422 com erro no campo senha | request: `spec/requests/registrations_spec.rb:45` `"á" * 36 + "a"` (73 bytes, 37 caracteres); `:47` `not_to change(User, :count)`; `:49` `have_http_status(:unprocessable_content)`; `:50` `assert_select "#password_error"`. Model: `spec/models/user_spec.rb:42-43` (72 válido, 73 inválido); `:47-48` (`"á" * 36` válido, `+ "a"` inválido) | ✅ PASS |
| Edge | usuário logado acessa `/registration/new` | página normal, sem regra especial | `spec/requests/registrations_spec.rb:68` `sign_in_as` (que verifica `redirect_to(root_url)`, `spec/support/authentication_helpers.rb:4`); `:72` `have_http_status(:ok)`; `:73` `assert_select "form[action=?]", registration_path` | ✅ PASS |
| Edge | usuário logado acessa `/session/new` | página normal, sem regra especial | `spec/requests/sessions_spec.rb:77` `sign_in_as user`; `:81` `have_http_status(:ok)`; `:82` `assert_select "form[action=?]", session_path` | ✅ PASS |

**Status**: ✅ 15/15 ACs e 2/2 edge cases têm evidência e verificam o resultado do spec. ⚠️ Os 5 spec-precision gaps estão listados abaixo.

### Spec-precision gaps

São decisões do spec, não lacunas de teste. Continuam em aberto e não reprovam a feature sozinhas.

1. **AUTH-09 "sem ler dado de usuário"**: o spec não diz como observar isso. O teste (`spec/requests/sessions_spec.rb:103`) só prova que a sessão de outro usuário continua lá. Hoje a única rota autenticada é `DELETE /session`, então "qualquer rota autenticada" está provado para um só endpoint. As próximas slices (`/accounts`) precisam repetir o teste.
2. **AUTH-10, 11, 13 e 14 sem status de redirect**: o spec diz "redirecionar" e não dá o status. Os testes usam `redirect_to(...)`, que aceita qualquer 3xx. AUTH-01, 06, 08 e 09 fixam o status, e os testes o verificam.
3. **AUTH-10 depois da janela**: o spec não diz o que acontece quando os 3 minutos acabam. Os testes assumem que o login volta a funcionar (`spec/requests/sessions_spec.rb:63-72`), que é o comportamento do `rate_limit`. O spec deveria registrar isso.
4. **AUTH-04 "8 caracteres"**: o spec não diz se o mínimo é medido em caracteres ou em bytes. O máximo diz "72 bytes", e os testes o medem em bytes (`spec/requests/registrations_spec.rb:45`, `spec/models/user_spec.rb:46-48`). Os testes do mínimo usam só ASCII, e aí as duas unidades dão o mesmo resultado.
5. **Novo nesta rodada: `PATCH /passwords/:token` com confirmação diferente**: o AUTH-13 só define o caso com senhas iguais. O spec não dá resultado para confirmação diferente nem para senha curta na redefinição. O código do gerador tem esse ramo (`app/controllers/passwords_controller.rb:25`), mas nenhum teste o cobre, e o mutante R2-8 sobrevive. Um resultado razoável seria redirecionar para o link de edição com erro e não trocar a senha, que é o que o código já faz. Para isso virar requisito, o spec precisa dizer.

---

## Discrimination Sensor

Worktree temporário em `scratchpad/verify-wt` (HEAD `66af7d2`). Apliquei uma mutação por vez e revertia com `git -C <wt> checkout -- .`. Cada mutação rodou `bundle exec rspec spec/models spec/requests` via `docker run` na rede `financial-control_default`. Linha de base no worktree: 31 examples, 0 failures.

**Alvo desta rodada (Fix 1 da rodada 1):**

| # | Mutation | File:line | Killed? | Killed by |
| - | -------- | --------- | ------- | --------- |
| N11 | `within: 3.minutes` → `1.minute` | `app/controllers/sessions_controller.rb:3` | ✅ Killed | `sessions_spec.rb:49` |
| M5 | `within: 3.minutes` → `30.minutes` | `app/controllers/sessions_controller.rb:3` | ✅ Killed | `sessions_spec.rb:63` |
| R2-1 | `within: 3.minutes` → `2.minutes` (janela mais próxima da fronteira) | `app/controllers/sessions_controller.rb:3` | ✅ Killed | `sessions_spec.rb:49` |

**Sobreviventes antigos, repetidos:**

| # | Mutation | File:line | Killed? | Killed by |
| - | -------- | --------- | ------- | --------- |
| M21 | `SessionsController#new` redireciona para `root` se `authenticated?` | `app/controllers/sessions_controller.rb:5-6` | ✅ Killed | `sessions_spec.rb:76` |
| M26 | cadastro corta senha e confirmação em 72 bytes antes de salvar | `app/controllers/registrations_controller.rb:9` | ✅ Killed | `registrations_spec.rb:44` |
| M16 | e-mail desconhecido dispara reset para `User.first` | `app/controllers/passwords_controller.rb:10-12` | ✅ Killed | `passwords_spec.rb:39` |

**Amostra nova (sessions, registrations, passwords, User e concern):**

| # | Mutation | File:line | Killed? | Killed by |
| - | -------- | --------- | ------- | --------- |
| R2-2 | cadastro redireciona para `root_url` em vez de `/accounts/new` | `app/controllers/registrations_controller.rb:13` | ✅ Killed | `registrations_spec.rb:12` |
| R2-3 | normalização sem `strip` | `app/models/user.rb:9` | ✅ Killed | `user_spec.rb:5`, `registrations_spec.rb:21` |
| R2-4 | `require_authentication` deixa passar sem sessão (`resume_session \|\| true`) | `app/controllers/concerns/authentication.rb:21` | ✅ Killed | `sessions_spec.rb:96` |
| R2-5 | aviso diferente para e-mail não cadastrado ("E-mail não encontrado") | `app/controllers/passwords_controller.rb:14` | ✅ Killed | `passwords_spec.rb:10` |
| R2-6 | remove `validates :password_confirmation, presence: true, on: :create` | `app/models/user.rb:7` | ✅ Killed | `user_spec.rb:30` |
| R2-7 | alerta do rate limit "Muitas tentativas." | `app/controllers/sessions_controller.rb:3` | ✅ Killed | `sessions_spec.rb:37`, `:49` |
| R2-8 | redefinição ignora a confirmação (`params.permit(:password)`) | `app/controllers/passwords_controller.rb:21` | ❌ Survived (fora dos ACs, ver precisão 5) | - |

**Sensor depth**: P0-full (auth, caminho crítico): 13 mutações manuais cobrindo os três controllers, o concern e o model.
**Sensor result**: 13 mutações, 12 mortas e 1 sobrevivente (R2-8). Todas as 12 mutações que quebram um comportamento definido no spec morreram. O R2-8 muda um ramo que o spec não define, e por isso fica registrado como spec-precision gap, não como fix task. Sensor PASS para o escopo do spec.

**Isolation check**: o `git status --porcelain` do repositório real foi igual ao baseline antes e depois do sensor (` M .agents/.skill-lock.json`, ` M .agents/.skill-lock.json.backup`, `?? .claude/skills/rails-dev/`, `?? .specs/LESSONS.md`, `?? .specs/features/authentication/validation.md`, `?? .specs/lessons.json`). Removi o worktree com `git worktree remove --force`, e `git worktree list` mostra só o principal. Não usei `git stash`.

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ Gerador nativo e um só controller escrito à mão (`RegistrationsController`, 23 linhas) |
| Surgical changes | ✅ `66af7d2` só acrescenta um teste |
| No scope creep | ⚠️ Igual às rodadas anteriores: o `rate_limit` de `PasswordsController#create` (`app/controllers/passwords_controller.rb:4`) e o ramo de falha do `update` (`:25`) vêm do gerador, ficam fora do spec e não têm teste |
| Matches patterns | ✅ CRUD convencional, `resource :registration` |
| Spec-anchored outcome check | ✅ Os valores verificados batem com o spec em todos os ACs |
| Per-layer Coverage Expectation (rotas: caminho feliz + edge + erro) | ⚠️ Todos os ACs e edge cases estão cobertos. O ramo de falha de `PATCH /passwords/:token` segue sem teste porque o spec não o define (precisão 5) |
| Every test maps to a spec requirement | ✅ O teste novo (`sessions_spec.rb:49`) corresponde ao AUTH-10. `root_spec.rb` corresponde à assunção "Destino após login" e `user_spec.rb:30` ao T6 |
| Documented guidelines followed | ✅ `~/.claude/rules/cli.md`, `~/.claude/rules/principles.md` |

---

## Edge Cases

- [x] Usuário logado vê `/registration/new` normalmente (`spec/requests/registrations_spec.rb:67-74`)
- [x] Usuário logado vê `/session/new` normalmente (`spec/requests/sessions_spec.rb:76-83`; M21 morto)
- [x] Senha > 72 bytes responde 422 com erro no campo senha (`spec/requests/registrations_spec.rb:44-51`; M26 morto)

---

## Ranked Gaps

Nenhum gap reprova a feature. Em ordem de prioridade:

1. **Spec-precision 5 (Minor)**: `PATCH /passwords/:token` com confirmação diferente ou senha curta não tem resultado no spec, e o mutante R2-8 sobrevive (`app/controllers/passwords_controller.rb:21,25`). Sugestão: acrescentar ao spec um AC "IF nova senha e confirmação diferem ou a senha tem menos de 8 caracteres THEN redirecionar para `/passwords/:token/edit` com erro e SHALL não trocar a senha" e cobri-lo em `spec/requests/passwords_spec.rb`.
2. **Spec-precision 1**: AUTH-09 está provado para uma só rota protegida. A slice `/accounts` precisa repetir o teste.
3. **Spec-precision 2**: fixar o status dos redirects em AUTH-10, 11, 13 e 14.
4. **Spec-precision 3**: registrar no spec que o login volta a funcionar depois da janela do AUTH-10.
5. **Spec-precision 4**: dizer se o mínimo de 8 do AUTH-04 é medido em caracteres ou em bytes.

---

## Requirement Traceability Update

O Verifier só escreve este arquivo. O orquestrador aplica esta atualização ao `spec.md`.

| Requirement | Previous Status | New Status |
| ----------- | --------------- | ---------- |
| AUTH-01 | Implementing | ✅ Verified |
| AUTH-02 | Implementing | ✅ Verified |
| AUTH-03 | Implementing | ✅ Verified |
| AUTH-04 | Implementing | ✅ Verified |
| AUTH-05 | Implementing | ✅ Verified |
| AUTH-06 | Implementing | ✅ Verified |
| AUTH-07 | Implementing | ✅ Verified |
| AUTH-08 | Implementing | ✅ Verified |
| AUTH-09 | Implementing | ✅ Verified (hoje só existe uma rota protegida) |
| AUTH-10 | Implementing | ✅ Verified |
| AUTH-11 | Implementing | ✅ Verified |
| AUTH-12 | Implementing | ✅ Verified |
| AUTH-13 | Implementing | ✅ Verified |
| AUTH-14 | Implementing | ✅ Verified |
| AUTH-15 | Implementing | ✅ Verified |

---

## Round History

| Round | Date | HEAD | Gate | Sensor | Verdict | Gaps |
| ----- | ---- | ---- | ---- | ------ | ------- | ---- |
| 0 | 2026-09-25 | `4ec245b` | 26 passed, 0 failed | 22/26 killed (M5, M16, M21, M26 sobreviveram) | FAIL | edge case de `/session/new` com usuário logado sem teste; AUTH-15 sem 422 no HTTP; janela do rate limit sem teste; negativo do AUTH-12 rodando com a tabela vazia |
| 1 | 2026-09-25 | `ecad19f` | 30 passed, 0 failed | 27/28 killed (N11 sobreviveu) | FAIL | duração da janela de 3 minutos do AUTH-10 sem teste |
| 2 | 2026-09-25 | `66af7d2` | 31 passed, 0 failed | 12/12 mortas no escopo do spec; 13 mutações no total, R2-8 sobreviveu fora dos ACs | PASS | nenhum gap de teste; novo spec-precision gap 5 (confirmação diferente na redefinição) |

O gap da rodada 1 foi fechado dentro do limite de 3 rodadas, então não é preciso escalar para o usuário.

---

## Summary

**Overall**: ✅ Ready

**Spec-anchored check**: 15/15 ACs e 2/2 edge cases verificam o resultado do spec; 5 spec-precision gaps sinalizados.
**Sensor**: 12/12 mortas no escopo do spec (13 no total, R2-8 sobreviveu fora dos ACs)
**Gate**: 31 passed, 0 failed; RuboCop e Brakeman limpos

**What works**: cadastro, login e logout respondem com os status exatos (302, 422 e 303). Credenciais inválidas dão uma única mensagem. O rate limit recusa a 11ª tentativa, continua recusando até o último segundo dos 3 minutos e libera depois. A redefinição de senha dá o mesmo aviso exista o e-mail ou não e não manda o reset para outro usuário. O e-mail enfileirado traz um link que funciona, e token adulterado ou expirado é recusado. O limite de 72 bytes é medido em bytes, no model e no HTTP. As duas páginas de edge case abrem para quem já está logado, e uma rota protegida sem sessão redireciona para o login.

**Issues found**: nenhum de teste. Um spec-precision gap novo: o spec não define o que acontece quando a confirmação difere na redefinição de senha (R2-8).

**Next steps**: o orquestrador aplica a atualização de traceability ao `spec.md`. Numa próxima revisão do spec, decidir os spec-precision gaps 1 a 5, com prioridade para o 5.
