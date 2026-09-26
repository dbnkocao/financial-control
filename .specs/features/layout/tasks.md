# Layout Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/layout/spec.md`
**Design**: nenhum arquivo próprio. AD-010 define `tailwindcss-rails` e componentes como helper `*_tag` + partial em `app/views/components/`, e as decisões menores ficam nas tarefas.
**Status**: Draft

---

## Test Coverage Matrix

> Gerado a partir do código, das guidelines e da spec; confirmar antes do Execute.
>
> Guidelines encontradas:
> - `~/.claude/rules/cli.md`
> - `~/.claude/rules/principles.md`
> - skill `rails-dev` (`view.md`: componente = helper + partial, views não consultam)
> - `.specs/STATE.md` AD-009/AD-010
>
> O piso são os testes existentes em `spec/requests/*_spec.rb` (`assert_select`, `sign_in_as`).

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Helper de componente (`*_tag` + partial) | unit (helper spec) | Todo atributo que a spec exige (`for`/`id`, `aria-*`, `role`, `id` de erro) e todo edge case listado | `spec/helpers/**/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/helpers` |
| Layout / view / controller | integration (request spec) | Toda tela da tarefa: estrutura exigida pela spec (`nav`, `role`, `aria-current`, `label`, componente usado), com e sem sessão, com e sem erro. Os textos existentes continuam iguais. | `spec/requests/**/*_spec.rb` | `docker compose run --rm web bundle exec rspec spec/requests` |
| Aparência (cor, espaçamento, 375px sem rolagem) | none automático; UAT visual | Capturas em 1280px e 375px de cada tela, aprovadas por Daniel (Assumption "Como a aparência é verificada") | - | UAT no Execute |
| Config (gem, Procfile, Docker, build de CSS) | none | - (build gate only) | - | build gate only |

## Gate Check Commands

> Gerado a partir de `~/.claude/rules/cli.md` e AD-009; confirmar antes do Execute. Tudo roda no container `web`.

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | After tasks with unit tests only | `docker compose run --rm web bundle exec rspec spec/models spec/services spec/jobs spec/helpers` |
| Full | After tasks with integration/e2e tests | `docker compose run --rm web bundle exec rspec` |
| Build | After phase completion or config-only tasks | `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"` |

---

## Execution Plan

Phases are ordered and run sequentially - each phase completes before the next begins, and tasks within a phase execute in order.

### Phase 1: Tailwind

Tailwind instalado, compilando em desenvolvimento (container) e antes dos testes.

```
T1
```

### Phase 2: Componentes e layout

Componentes reutilizáveis e o layout base.

```
T2 → T3 → T4
```

### Phase 3: Telas existentes

Telas de authentication e accounts com os componentes.

```
T5 → T6
```

---

## Task Breakdown

### T1: Instalar Tailwind e compilar no Docker e nos testes

**What**:
- `bundle add tailwindcss-rails` e `bin/rails tailwindcss:install`, que carrega `stylesheet_link_tag :tailwind` no layout.
- `Procfile.dev` com o server em `-b 0.0.0.0` e `tailwindcss:watch[always]`.
- O serviço `web` passa a rodar `bin/dev`.
- A folha compilada fica fora do git (`app/assets/builds`).
- O CSS é gerado antes do RSpec: `spec/rails_helper.rb` roda `tailwindcss:build` quando a folha não existe, para `bundle exec rspec` funcionar num clone limpo.

**Where**: `Procfile.dev`, `compose.yaml`, `spec/rails_helper.rb`
**Depends on**: None
**Reuses**: serviço `web` (AD-009)
**Requirement**: LAY-01

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Request spec: `GET /session/new` tem `link[rel=stylesheet]` com `href` da folha `tailwind` (LAY-01)
- [x] `docker compose up -d web` sobe server e watcher; `curl localhost:3000/session/new` responde 200 e a folha `tailwind-*.css` responde 200
- [x] `rm -rf app/assets/builds/*` seguido de `docker compose run --rm web bundle exec rspec` passa (build automático antes dos testes)
- [x] Gate check passes: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"`
- [x] Test count: 1+ exemplo novo, nenhum removido

**Tests**: integration
**Gate**: build

**Commit**: `build(layout): add tailwind compiled in docker and before specs`

---

### T2: Componente de campo de formulário

**What**: Helper `field_tag(form, attribute, type: :text_field, label: nil, **options)` com partial `components/_field`.
- Renderiza o `label` ligado ao campo (`for` = `id`).
- Renderiza o campo com classes do Tailwind.
- Com erro:
  - o campo recebe `aria-invalid="true"` e `aria-describedby="<atributo>_error"`;
  - o componente mostra a mensagem com todas as mensagens do atributo juntas, no `id` `<atributo>_error`.
- Substitui `field_error`: depois do T5 e do T6, o `field_error` sai do `ApplicationHelper`.

**Where**: `app/helpers/components_helper.rb`
**Depends on**: None (Phase 1 completa)
**Reuses**: `field_error` (`app/helpers/application_helper.rb`) como origem do `id` de erro; `form_with` do Rails
**Requirement**: LAY-08, LAY-09, LAY-10, LAY-16

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Helper spec: o `label` tem `for` igual ao `id` do campo (LAY-08)
- [x] Helper spec: com erro, o campo tem `aria-invalid="true"` e `aria-describedby="email_address_error"` (LAY-09)
- [x] Helper spec: com erro, existe `#email_address_error` com a mensagem; sem erro, não existe `aria-invalid` nem `#email_address_error` (LAY-10)
- [x] Helper spec: dois erros no mesmo atributo aparecem os dois em `#<atributo>_error` (LAY-16)
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/models spec/services spec/jobs spec/helpers`
- [x] Test count: 4+ exemplos novos, nenhum removido

**Tests**: unit
**Gate**: quick

**Commit**: `feat(layout): accessible form field component`

---

### T3: Componentes de cartão, botão, tabela e estado vazio

**What**: Um componente por helper, cada um com a sua partial em `app/views/components/`. Os helpers só marcam estrutura e classes, sem consultar nada.
- `card_tag(&block)`: cartão centralizado.
- Botões (o nome `button_tag` já existe no Rails), com as classes de `button_classes(variant)`, variantes `:primary`, `:secondary` e `:danger`, usadas também pelo `submit` dos formulários:
  - `link_button_tag`: link com cara de botão;
  - `action_button_tag`: `button_to`, que aceita `confirm:`.
  - Os botões não têm partial: `link_to`/`button_to` com as classes bastam.
- `table_tag(headers:, &block)`: tabela que não gera rolagem horizontal, com quebra de linha nas células.
- `empty_state_tag(message, &block)`: mensagem do estado vazio mais a ação.

**Where**: `app/helpers/components_helper.rb` (modify)
**Depends on**: T2
**Reuses**: padrão do T2
**Requirement**: LAY-12, LAY-13, LAY-14, LAY-17

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Helper spec: `card_tag` envolve o conteúdo num elemento com `data-component="card"`
- [x] Helper spec: `link_button_tag` gera `a[href]` e `action_button_tag` gera `form[action]` com `data-turbo-confirm` quando recebe `confirm:`
- [x] Helper spec: `table_tag` gera `table` com um `th` por cabeçalho, e as células quebram texto (classe de quebra presente)
- [x] Helper spec: `empty_state_tag` mostra a mensagem e o conteúdo do bloco em `data-component="empty-state"`
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec spec/models spec/services spec/jobs spec/helpers`
- [x] Test count: 4+ exemplos novos, nenhum removido

**Tests**: unit
**Gate**: quick

**Commit**: `feat(layout): card, button, table and empty state components`

---

### T4: Layout base com navegação, avisos e título

**What**: `application.html.erb` reescrito:
- `<title>` montado por `page_title` ("Controle de Gastos", ou "<título> · Controle de Gastos").
- Com sessão, `nav` com "Controle de Gastos" (link para `/`), "Contas" e "Sair".
- `nav_link_tag` marca `aria-current="page"` quando a seção atual é a do link, comparando pelo `controller_name`.
- Avisos: `notice` com `role="status"` e `alert` com `role="alert"`.
- `main` com largura máxima.

**Where**: `app/views/layouts/application.html.erb`
**Depends on**: T3
**Reuses**: `authenticated?` do concern `Authentication`; `link_button_tag`/`action_button_tag` do T3
**Requirement**: LAY-02, LAY-03, LAY-04, LAY-05, LAY-06, LAY-07

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Request spec: com sessão, `GET /accounts` tem `nav` com link "Controle de Gastos" para `/`, link "Contas" para `/accounts` e botão "Sair" (LAY-02)
- [x] Request spec: sem sessão, `GET /session/new` não tem `nav` (LAY-03)
- [x] Request spec: em `/accounts` e `/accounts/new` o link "Contas" tem `aria-current="page"` (LAY-04)
- [x] Request spec: depois de criar conta, o aviso está em `[role=status]`; depois de login inválido, o erro está em `[role=alert]` (LAY-05, LAY-06)
- [x] Request spec: `/accounts` tem `<title>` "Contas · Controle de Gastos" (LAY-07)
- [x] Gate check passes: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"` (fim da Phase 2)
- [x] Test count: 6+ exemplos novos, nenhum removido

**Tests**: integration
**Gate**: build

**Commit**: `feat(layout): base layout with navigation, notices and title`

---

### T5: Telas de visitante com cartão e campos acessíveis

**What**: Login, cadastro, esqueci a senha e nova senha passam a usar `card_tag`, `field_tag` e os botões do T3, sem mudar nenhum texto.

**Where**: `app/views/sessions/new.html.erb`, `app/views/registrations/new.html.erb`, `app/views/passwords/new.html.erb`, `app/views/passwords/edit.html.erb`
**Depends on**: None (Phase 2 completa)
**Reuses**: componentes do T2 e do T3
**Requirement**: LAY-08, LAY-11, LAY-12

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Request spec: as 4 telas renderizam `[data-component=card]` (LAY-12)
- [x] Request spec: em cada uma das 4 telas, todo `input` visível tem `label[for]` correspondente (LAY-08, LAY-11)
- [x] Request spec: cadastro com e-mail repetido tem `#user_email_address[aria-invalid=true][aria-describedby=email_address_error]` (LAY-09 aplicado)
- [x] Os specs existentes de sessions, registrations e passwords passam sem mudança de texto esperado
- [x] Gate check passes: `docker compose run --rm web bundle exec rspec`
- [x] Test count: 3+ exemplos novos, nenhum removido

**Tests**: integration
**Gate**: full

**Commit**: `feat(layout): guest pages with card and accessible fields`

---

### T6: Telas de contas com tabela, botões e estado vazio

**What**:
- `accounts/index` usa `table_tag` e o estado vazio "Nenhuma conta cadastrada" com o botão "Nova conta". Com contas, o link "Nova conta" continua acima da tabela.
- "Editar" é `link_button_tag` e "Apagar" é `action_button_tag` com o mesmo `confirm`.
- `_form` passa a usar `field_tag`.
- `field_error` sai do `ApplicationHelper`.

**Where**: `app/views/accounts/index.html.erb`, `app/views/accounts/_form.html.erb`, `app/helpers/application_helper.rb`
**Depends on**: T5
**Reuses**: componentes do T2 e do T3
**Requirement**: LAY-11, LAY-13, LAY-14, LAY-17

**Tools**:

- MCP: NONE
- Skill: rails-dev

**Done when**:

- [x] Request spec: sem contas, `/accounts` tem `[data-component=empty-state]` com "Nenhuma conta cadastrada" e link "Nova conta" para `/accounts/new` (LAY-14)
- [x] Request spec: com contas, a lista está em `table`, "Editar" é um link e "Apagar" é um form com a confirmação da spec de accounts (LAY-13)
- [x] Request spec: formulário de nova conta e de edição com `label[for]` em todo campo; nome repetido deixa `#account_name[aria-invalid=true]` (LAY-08, LAY-11)
- [x] Request spec: conta com nome de 60+ caracteres aparece inteira na célula (LAY-17 estrutural; a quebra em 375px vai para a UAT)
- [x] Os specs existentes de accounts passam sem mudança de texto esperado
- [x] Gate check passes: `docker compose run --rm web bash -c "bundle exec rubocop && bin/brakeman --no-pager -q && bundle exec rspec"` (fim da Phase 3)
- [x] Test count: 4+ exemplos novos, nenhum removido

**Tests**: integration
**Gate**: build

**Commit**: `feat(layout): accounts pages with table, buttons and empty state`

---

## UAT visual (Execute, depois do T6)

- Abrir as 7 telas no navegador com `claude-in-chrome`, em 1280px e 375px: login, cadastro, esqueci a senha, nova senha, lista de contas (vazia e com contas), nova conta e editar conta.
- Guardar as capturas e mostrar a Daniel.
- Isso cobre LAY-15 e a parte visual de LAY-12, LAY-13, LAY-14 e LAY-17.

---

## Phase Execution Map

```
Phase 1 → Phase 2 → Phase 3

Phase 1:  T1
Phase 2:  T2 → T3 → T4
Phase 3:  T5 → T6
```

São 6 tarefas, que cabem num lote só, então a execução é inline. Depois do T6 vêm a UAT visual e o Verifier.

---

## Task Granularity Check

| Task | Scope | Status |
| ---- | ----- | ------ |
| T1: Tailwind + build | 1 gem e o seu passo de build em 3 arquivos de configuração | ⚠️ Vários arquivos, mas é uma operação só (instalar e compilar) |
| T2: campo | 1 helper + 1 partial | ✅ Granular |
| T3: cartão, botão, tabela, estado vazio | 4 helpers pequenos no mesmo arquivo | ⚠️ Coesos: mesmo padrão, sem lógica |
| T4: layout | 1 layout + `page_title`/`nav_link_tag` | ✅ Granular |
| T5: telas de visitante | 4 views, mesma troca mecânica | ⚠️ Mesma mudança repetida; separar geraria 4 commits idênticos |
| T6: telas de contas | 2 views + remoção do helper antigo | ✅ Granular |

## Diagram-Definition Cross-Check

| Task | Depends On (task body) | Diagram Shows | Status |
| ---- | ---------------------- | ------------- | ------ |
| T1 | None | início da Phase 1 | ✅ Match |
| T2 | None (Phase 1 completa) | início da Phase 2 | ✅ Match |
| T3 | T2 | T2 → T3 | ✅ Match |
| T4 | T3 | T3 → T4 | ✅ Match |
| T5 | None (Phase 2 completa) | início da Phase 3 | ✅ Match |
| T6 | T5 | T5 → T6 | ✅ Match |

## Test Co-location Validation

| Task | Code Layer Created/Modified | Matrix Requires | Task Says | Status |
| ---- | --------------------------- | --------------- | --------- | ------ |
| T1 | Config + layout (link da folha) | integration (layout) | integration | ✅ OK |
| T2 | Helper de componente | unit | unit | ✅ OK |
| T3 | Helper de componente | unit | unit | ✅ OK |
| T4 | Layout / view | integration | integration | ✅ OK |
| T5 | Views | integration | integration | ✅ OK |
| T6 | Views + helper (remoção) | integration | integration | ✅ OK |
