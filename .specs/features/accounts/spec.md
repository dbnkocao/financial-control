# Accounts Specification

Fonte: `.design/controle-de-gastos.md` › Account. Slice 2 de 6. Depende de: authentication.

## Problem Statement

Cada arquivo importado vem de uma fonte: conta Nubank (CSV), cartão Nubank (PDF) ou cartão XP (PDF). A `Account` registra essa fonte e o seu `kind`, que escolhe o importador (AD-004). Sem ela o `Import` não sabe como ler o arquivo.

## Goals

- [ ] Usuário novo cadastra as 3 fontes em menos de 1 minuto a partir de `/accounts/new`.
- [ ] Nenhuma `Account` troca de `kind` depois de criada.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Conta Itaú e conta XP | sem transações hoje; entram depois como novo `kind` + importador |
| Saldo de conta, investimentos | fora do problema |
| Página de detalhe (`show`) da conta | design lista só index, new, create, edit, update, destroy |
| Open Finance | regulado, exige credenciamento |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Rótulos de `kind` na interface | `nubank_checking` → "Conta Nubank", `nubank_card` → "Cartão Nubank", `xp_card` → "Cartão XP" | textos em português; o rótulo aparece na mensagem de arquivo não reconhecido (imports) | n |
| Unicidade do nome | sem diferenciar maiúsculas, após `strip`, por usuário | "Nubank" e "nubank" confundem o usuário na lista | n |
| Destino após criar/editar | redirect (302) para `/accounts` com aviso | index é a única lista; não há `show` | n |
| Confirmação antes de apagar | `data-turbo-confirm` com "Apagar a conta <nome> e todas as transações dela?" | design pede confirmação; Turbo nativo, sem JS extra | n |
| Ordem da lista | por nome, ascendente | lista curta (3 fontes) | n |
| Status do redirect depois de apagar | 303 `see_other`, não 302 | redirect depois de `DELETE` precisa de 303 para o navegador/Turbo seguir com `GET`; mesmo critério de AUTH-08; corrigido no Execute do T4 | n |
| Tabela `imports`/`transactions` ainda não existe nesta slice | `dependent: :destroy` é declarado quando a slice imports criar as associações | ordem das slices; AC 7 é verificado de ponta a ponta na slice imports | n |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Cadastrar e listar fontes ⭐ MVP

**User Story**: Como usuário, quero cadastrar minhas contas e cartões com o tipo certo para que cada arquivo seja lido pelo importador certo.

**Why P1**: `Import` exige uma `Account`.

**Acceptance Criteria**:

1. WHILE o usuário não tem nenhuma `Account`, WHEN ele abre `/accounts` THEN o sistema SHALL mostrar uma lista vazia com o botão "Nova conta" apontando para `/accounts/new`.
2. WHEN o usuário envia `POST /accounts` com `name` não vazio e `kind` em `nubank_checking`, `nubank_card` ou `xp_card` THEN o sistema SHALL gravar a `Account` para o usuário da sessão e redirecionar (302) para `/accounts`.
3. IF o `name` já existe em outra `Account` do mesmo usuário (sem diferenciar maiúsculas) THEN o sistema SHALL responder 422 com erro no campo nome e SHALL não gravar.
4. WHEN outro usuário já tem uma `Account` com o mesmo `name` THEN o sistema SHALL aceitar o cadastro.
5. IF `name` está vazio ou `kind` está fora do enum THEN o sistema SHALL responder 422 com erro no campo e SHALL não gravar.
6. The system SHALL listar em `/accounts` só as `Account` do usuário da sessão, ordenadas por nome, cada uma com nome e rótulo do `kind`.

**Independent Test**: criar "Nubank" (Conta Nubank) e ver na lista; repetir o nome e ver 422.

---

### P1: Editar e apagar fontes ⭐ MVP

**User Story**: Como usuário, quero renomear ou apagar uma fonte, inclusive com tudo que foi importado nela.

**Why P1**: é o caminho para desfazer uma fonte criada errada.

**Acceptance Criteria**:

1. WHEN o usuário envia `PATCH /accounts/:id` com novo `name` válido THEN o sistema SHALL gravar o nome e redirecionar (302) para `/accounts`.
2. IF `PATCH /accounts/:id` traz `kind` THEN o sistema SHALL manter o `kind` original.
3. The system SHALL não exibir o campo `kind` no formulário de edição.
4. WHEN o usuário confirma `DELETE /accounts/:id` THEN o sistema SHALL apagar a `Account`, seus `Import` e suas `Transaction`, e redirecionar (303) para `/accounts`.
5. IF `:id` pertence a outro usuário em `edit`, `update` ou `destroy` THEN o sistema SHALL responder 404 e SHALL não alterar nada.

**Independent Test**: renomear uma conta e ver o nome novo; tentar editar a conta de outro usuário e receber 404.

---

## Edge Cases

- IF `name` vem com espaços nas pontas THEN o sistema SHALL gravar sem eles e comparar unicidade sem eles.

## Implicit-Requirement Sweep

- Input validation: cadastro AC 3-5, edge case.
- Auth boundaries: edição AC 5, listagem AC 6 (AD-005).
- Data lifecycle: edição AC 4 (apagar em cascata).
- State-transition integrity: `kind` imutável (edição AC 2-3).
- Remaining dimensions N/A for this scope - CRUD síncrono de um usuário, sem chamada externa.

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| ACCT-01 | P1: Cadastrar e listar - AC 1 | T2 | Implementing |
| ACCT-02 | P1: Cadastrar e listar - AC 2 | T2 | Implementing |
| ACCT-03 | P1: Cadastrar e listar - AC 3 | T1, T2 | Implementing |
| ACCT-04 | P1: Cadastrar e listar - AC 4 | T1 | Implementing |
| ACCT-05 | P1: Cadastrar e listar - AC 5 | T1, T2 | Implementing |
| ACCT-06 | P1: Cadastrar e listar - AC 6 | T2 | Implementing |
| ACCT-07 | P1: Editar e apagar - AC 1 | T3 | Implementing |
| ACCT-08 | P1: Editar e apagar - AC 2 | T1, T3 | Implementing |
| ACCT-09 | P1: Editar e apagar - AC 3 | T3 | Implementing |
| ACCT-10 | P1: Editar e apagar - AC 4 | T4 (+ cascata na slice imports) | Implementing |
| ACCT-11 | P1: Editar e apagar - AC 5 | T3, T4 | Implementing |
| ACCT-12 | Edge Cases - strip do nome | T1 | Implementing |

**Coverage:** 12 total, 12 mapped to tasks, 0 unmapped

---

## Success Criteria

- [ ] As 3 fontes de Daniel cadastradas pela interface, sem console.
- [ ] Request spec prova 404 em cada ação com `:id` de outro usuário.
