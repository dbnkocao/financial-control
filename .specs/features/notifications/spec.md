# Notifications Specification

Fonte: pedido de Daniel em 2026-11-15 ("Vamos adicionar um sino de notificação, para informar que a importação foi concluída, a atualização do sino deve ser feita via action cable"). Decisões confirmadas via AskUserQuestion: tabela `notifications`, notificar `completed` e `failed`, lida ao clicar no item. Depende de: imports (`Import`, `Imports::Process`, `ImportJob`), layout (header, `icon_tag`, `disclosure_controller.js`), AD-005, AD-007, AD-009, AD-015.

## Problem Statement

A importação roda em segundo plano. Hoje o usuário só sabe que ela terminou se ficar na página da importação, e mesmo essa atualização ao vivo não funciona em desenvolvimento: o `cable.yml` usa `async`, que não entrega o broadcast feito no container `jobs`. Um sino no header, atualizado por Action Cable, avisa em qualquer tela.

## Goals

- [ ] Ao terminar uma importação (`completed` ou `failed`), o sino de qualquer tela aberta do dono mostra o número de não lidas sem recarregar.
- [ ] Clicar na notificação leva à importação e a marca como lida.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Notificar outros eventos (início, `processing`, categorização) | o pedido é a importação concluída |
| "Marcar todas como lidas" | decisão: lida ao clicar no item |
| Página de listagem de notificações | o dropdown com as 10 mais recentes basta |
| Atualizar outras abas ao marcar como lida | elas se acertam no próximo carregamento |
| Notificação por e-mail ou push do navegador | não pedido |
| Apagar notificações à mão | some junto com a importação |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | --------------- | --------- | ---------- |
| Onde guardar | tabela `notifications` (`user_id`, `import_id` único, `read_at`) | escolha de Daniel | y |
| Quais desfechos | `completed` e `failed` | escolha de Daniel | y |
| Quando vira lida | ao clicar no item; a requisição marca `read_at` e redireciona | escolha de Daniel | y |
| Estado "lida" | coluna `read_at` (timestamp), não um registro separado | KISS (`principles.md`); a data já é o único dado do estado | n |
| Quantas no dropdown | as 10 mais recentes, por `created_at` desc, `id` desc | sem página de listagem | n |
| Texto do item | "Importação de <account_name> concluída" ou "Importação de <account_name> falhou", com a data `%d/%m/%Y %H:%M` | `Import#account_name` já cobre o caminho de IA sem conta | n |
| Badge | o número exato de não lidas; ausente quando 0 | sem limite "9+" num app de um usuário | n |
| Adapter do Action Cable em development | `solid_cable`, com o banco `financial_control_development_cable` | AD-007 já define Solid Cable; `async` não atravessa processos | n |
| Adapter em test | continua `test` (E2E roda jobs inline no mesmo processo) | o adapter `test` herda o `async` e entrega no mesmo processo | n |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Ser avisado quando a importação termina ⭐ MVP

**User Story**: Como usuário, quero ver no sino que minha importação terminou para não precisar ficar na página dela.

**Why P1**: é o pedido.

**Acceptance Criteria**:

1. NOTIF-01: WHEN `Imports::Process` termina um `Import` em `completed` THEN the system SHALL criar uma `Notification` do dono do import, ligada a ele, com `read_at` nulo.
2. NOTIF-02: WHEN `Imports::Process` termina um `Import` em `failed` THEN the system SHALL criar uma `Notification` do dono do import, ligada a ele, com `read_at` nulo.
3. NOTIF-03: IF já existe uma `Notification` para o import THEN the system SHALL manter uma só (índice único em `notifications.import_id`).
4. NOTIF-04: WHEN a `Notification` é criada THEN the system SHALL fazer broadcast de um `replace` do alvo `notification_bell` no stream `[user, :notifications]`, com o badge igual ao número de não lidas do usuário.
5. NOTIF-05: WHILE o usuário está autenticado the system SHALL mostrar no header um botão "Notificações" com o badge `data-notification-count` igual ao número de não lidas, e nenhum badge quando esse número é 0.
6. NOTIF-06: WHILE o usuário está autenticado the system SHALL listar no dropdown do sino as 10 notificações mais recentes dele, cada uma com "Importação de <account_name> concluída" ou "Importação de <account_name> falhou" e a data `%d/%m/%Y %H:%M`, e "Nenhuma notificação" quando não há nenhuma.
7. NOTIF-07: WHILE o usuário está autenticado the system SHALL inscrever a página no stream `[user, :notifications]`.

**Independent Test**: abrir `/imports` numa aba, rodar o processamento de um import pendente, ver o badge "1" aparecer sem recarregar.

---

### P1: Abrir a importação pela notificação ⭐ MVP

**User Story**: Como usuário, quero clicar na notificação para ver a importação e tirar o aviso do sino.

**Why P1**: sem isso o badge nunca diminui.

**Acceptance Criteria**:

1. NOTIF-08: WHEN o usuário envia `POST /notifications/:id/reading` de uma notificação dele THEN the system SHALL gravar `read_at` e redirecionar para `/imports/:import_id` com status 303.
2. NOTIF-09: IF a notificação é de outro usuário THEN the system SHALL responder 404 e não gravar `read_at`.
3. NOTIF-10: IF o visitante não está autenticado THEN the system SHALL redirecionar para `/session/new` e não gravar `read_at`.
4. NOTIF-11: WHEN uma notificação já lida é enviada de novo THEN the system SHALL manter o `read_at` original e redirecionar para a importação com status 303.

**Independent Test**: com uma notificação não lida, clicar no item: abre a importação e o badge some.

---

### P1: Ciclo de vida e entrega em desenvolvimento ⭐ MVP

**User Story**: Como Daniel, quero que o aviso chegue ao navegador em desenvolvimento e que não sobre notificação de importação apagada.

**Why P1**: sem o adapter certo o sino nunca atualiza no Docker Compose.

**Acceptance Criteria**:

1. NOTIF-12: WHEN um `Import` é apagado THEN the system SHALL apagar a notificação dele.
2. NOTIF-13: WHEN um `User` é apagado THEN the system SHALL apagar as notificações dele.
3. NOTIF-14: WHILE em development the system SHALL usar o adapter `solid_cable` do Action Cable, no banco `cable` (`financial_control_development_cable`).

**Independent Test**: com `web` e `jobs` recriados, importar um CSV numa aba e ver o badge subir em outra.

---

## Edge Cases

- IF o processamento é executado de novo para um import que já tem notificação THEN the system SHALL não criar uma segunda (NOTIF-03).
- WHEN o import termina pelo caminho de IA sem conta (falha na geração) THEN the system SHALL usar `new_account_name` no texto (NOTIF-06).

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| NOTIF-01 | P1: Ser avisado | T4 | Implementing |
| NOTIF-02 | P1: Ser avisado | T4 | Implementing |
| NOTIF-03 | P1: Ser avisado | T2 | Implementing |
| NOTIF-04 | P1: Ser avisado | T3 | Implementing |
| NOTIF-05 | P1: Ser avisado | T5 | Implementing |
| NOTIF-06 | P1: Ser avisado | T5 | Implementing |
| NOTIF-07 | P1: Ser avisado | T5 | Implementing |
| NOTIF-08 | P1: Abrir pela notificação | T5 | Implementing |
| NOTIF-09 | P1: Abrir pela notificação | T5 | Implementing |
| NOTIF-10 | P1: Abrir pela notificação | T5 | Implementing |
| NOTIF-11 | P1: Abrir pela notificação | T5 | Implementing |
| NOTIF-12 | P1: Ciclo de vida | T2 | Implementing |
| NOTIF-13 | P1: Ciclo de vida | T2 | Implementing |
| NOTIF-14 | P1: Ciclo de vida | T1 | Implementing |

**Coverage:** 14 total, 14 mapped to tasks, 0 unmapped

---

## Success Criteria

- [ ] Uma importação real em development faz o badge subir numa aba aberta sem recarregar.
- [ ] Clicar na notificação abre a importação e o badge zera.
