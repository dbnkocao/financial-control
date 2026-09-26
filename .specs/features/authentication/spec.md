# Authentication Specification

Fonte: `.design/controle-de-gastos.md` › Authentication. Slice 1 de 6.

## Problem Statement

O app guarda o histórico financeiro de Daniel e precisa de cadastro e login próprios. O curso exige autenticação sem gem, com os recursos nativos do Rails. Sem esta slice nenhuma outra tem dono para os dados (AD-005).

## Goals

- [ ] Visitante cria conta e cai em `/accounts/new` já logado, num único envio de formulário.
- [ ] Nenhuma rota autenticada devolve dado sem sessão válida.
- [ ] Usuário que esqueceu a senha a redefine sem ajuda, e a resposta não revela se o e-mail existe.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Gem de autenticação (Devise, Rodauth etc.) | restrição do curso (AD-006) |
| Confirmação de e-mail no cadastro | não pedida no design; um usuário |
| Login social / OAuth / 2FA | não pedido |
| Mais de um usuário por conjunto de dados | uso individual |
| Colunas extras em `users` e `sessions` | design: "nenhuma coluna extra" |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Base do código | `bin/rails generate authentication` + `RegistrationsController` escrito à mão | gerador não cria cadastro | y |
| Tamanho mínimo da senha | 8 caracteres; máximo 72 bytes (limite do `has_secure_password`) | gerador não impõe mínimo; 8 é o piso usual | n |
| Comparação de e-mail | e-mail normalizado com `strip` + `downcase` antes de gravar e buscar (como o gerador faz) | "Fulano@x.com" e "fulano@x.com" são o mesmo cadastro | y |
| Destino após login | `root_path`; até a slice Report existir, `root` aponta para `/accounts` | Report define `GET /` → mês corrente | n |
| Limite de tentativas de login | o do gerador: 10 tentativas por 3 minutos em `POST /session` | já vem pronto, custo zero | n |
| Validade do link de redefinição | a do gerador (15 minutos, token de `has_secure_password`) | já vem pronto | n |
| Envio do e-mail de redefinição | `deliver_later` via Solid Queue; em desenvolvimento o e-mail só aparece no log | entrega em produção depende do deploy, que o design não cobre | n |
| Textos | em português; mensagens do gerador traduzidas | design: textos de interface em português | y |
| Status do redirect no logout | 303 `see_other` (o do gerador), não 302 | redirect depois de `DELETE` precisa de 303 para o navegador/Turbo seguir com `GET`; corrigido no Execute do T5 | n |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Cadastro ⭐ MVP

**User Story**: Como visitante, quero criar minha conta com e-mail e senha para começar a importar meus gastos.

**Why P1**: sem usuário não há dono para nenhum dado.

**Acceptance Criteria**:

1. WHEN um visitante envia `POST /registration` com `email_address` novo, `password` e `password_confirmation` iguais e com 8+ caracteres THEN o sistema SHALL criar o `User`, abrir uma sessão e redirecionar (302) para `/accounts/new`.
2. IF o `email_address` já está cadastrado (após `strip` + `downcase`) THEN o sistema SHALL responder 422 com "E-mail já cadastrado" no campo e-mail e SHALL não criar `User`.
3. IF `password` e `password_confirmation` diferem THEN o sistema SHALL responder 422 com erro no campo de confirmação e SHALL não criar `User`.
4. IF `password` tem menos de 8 caracteres THEN o sistema SHALL responder 422 com erro no campo senha e SHALL não criar `User`.
5. IF `email_address` está vazio ou sem formato de e-mail THEN o sistema SHALL responder 422 com erro no campo e-mail e SHALL não criar `User`.

**Independent Test**: enviar o formulário de cadastro e ver `/accounts/new` com o usuário logado; repetir o e-mail e ver 422.

---

### P1: Login e logout ⭐ MVP

**User Story**: Como usuário cadastrado, quero entrar e sair para acessar só os meus dados.

**Why P1**: todas as outras slices exigem sessão.

**Acceptance Criteria**:

1. WHEN o usuário envia `POST /session` com e-mail e senha corretos THEN o sistema SHALL abrir uma sessão e redirecionar (302) para `root_path`.
2. IF o e-mail não existe ou a senha está errada THEN o sistema SHALL responder 422 com "E-mail ou senha inválidos", a mesma mensagem nos dois casos, e SHALL não abrir sessão.
3. WHEN o usuário envia `DELETE /session` THEN o sistema SHALL apagar a sessão e redirecionar (303) para `/session/new`.
4. WHEN um visitante sem sessão acessa qualquer rota autenticada THEN o sistema SHALL redirecionar (302) para `/session/new` sem ler dado de usuário.
5. IF o mesmo cliente faz mais de 10 `POST /session` em 3 minutos THEN o sistema SHALL recusar a tentativa e redirecionar para `/session/new` com "Tente novamente mais tarde."

**Independent Test**: logar, acessar `/accounts`, deslogar, acessar `/accounts` e ser mandado para `/session/new`.

---

### P2: Recuperação de senha

**User Story**: Como usuário que esqueceu a senha, quero redefini-la por e-mail.

**Why P2**: o uso diário funciona sem ela, mas sem ela uma senha esquecida trava o acesso ao histórico.

**Acceptance Criteria**:

1. WHEN alguém envia `POST /passwords` com qualquer e-mail THEN o sistema SHALL redirecionar para `/session/new` com o mesmo aviso "Se o e-mail estiver cadastrado, você receberá as instruções", exista o e-mail ou não.
2. WHEN o e-mail enviado em `POST /passwords` pertence a um `User` THEN o sistema SHALL enfileirar um e-mail com link `/passwords/:token/edit`.
3. WHEN o usuário envia nova senha e confirmação iguais por `PATCH /passwords/:token` com token válido THEN o sistema SHALL trocar a senha e redirecionar para `/session/new` com "Senha redefinida".
4. IF o token está expirado ou é inválido THEN o sistema SHALL redirecionar para `/passwords/new` com "Link de redefinição inválido ou expirado" e SHALL não trocar a senha.
5. IF, com token válido, `password` e `password_confirmation` diferem ou `password` tem menos de 8 caracteres THEN o sistema SHALL redirecionar para `/passwords/:token/edit` com "As senhas não conferem ou têm menos de 8 caracteres." e SHALL não trocar a senha.

**Independent Test**: pedir redefinição, abrir o link do e-mail enfileirado, trocar a senha e logar com a nova.

---

## Edge Cases

- IF o usuário já logado acessa `/registration/new` ou `/session/new` THEN o sistema SHALL mostrar a página normalmente (sem regra especial) - nenhum dado é exposto.
- IF a senha tem mais de 72 bytes THEN o sistema SHALL responder 422 com erro no campo senha.

## Implicit-Requirement Sweep

- Input validation: AC cadastro 2-5, edge case de 72 bytes.
- Auth boundaries & rate limits: login 4-5.
- Failure states: 422 sem gravar nada (cadastro 2-5, login 2).
- Data lifecycle: sessão dura até logout (cookie permanente do gerador); token de redefinição expira em 15 min.
- Remaining dimensions (concorrência, idempotência, dependência externa, transições de estado, observabilidade) N/A for this scope - formulários síncronos de um usuário; e-mail em fila não bloqueia a resposta.

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| AUTH-01 | P1: Cadastro - AC 1 | T7 | Verified |
| AUTH-02 | P1: Cadastro - AC 2 | T6, T7 | Verified |
| AUTH-03 | P1: Cadastro - AC 3 | T6, T7 | Verified |
| AUTH-04 | P1: Cadastro - AC 4 | T6, T7 | Verified |
| AUTH-05 | P1: Cadastro - AC 5 | T6, T7 | Verified |
| AUTH-06 | P1: Login e logout - AC 1 | T5 | Verified |
| AUTH-07 | P1: Login e logout - AC 2 | T5 | Verified |
| AUTH-08 | P1: Login e logout - AC 3 | T5 | Verified |
| AUTH-09 | P1: Login e logout - AC 4 | T5 | Verified |
| AUTH-10 | P1: Login e logout - AC 5 | T5 | Verified |
| AUTH-11 | P2: Recuperação de senha - AC 1 | T8 | Verified |
| AUTH-12 | P2: Recuperação de senha - AC 2 | T8 | Verified |
| AUTH-13 | P2: Recuperação de senha - AC 3 | T8 | Verified |
| AUTH-14 | P2: Recuperação de senha - AC 4 | T8 | Verified |
| AUTH-15 | Edge Cases - senha > 72 bytes | T6 | Verified |
| AUTH-16 | P2: Recuperação de senha - AC 5 | T8 | Implementing |

**Coverage:** 16 total, 16 mapped to tasks, 0 unmapped

---

## Success Criteria

- [ ] Cadastro → `/accounts/new` logado em um envio.
- [ ] Zero rotas autenticadas acessíveis sem sessão (request specs cobrem cada controller).
