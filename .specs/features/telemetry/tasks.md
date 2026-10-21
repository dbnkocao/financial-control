# Telemetry Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/telemetry/spec.md`
**Design**: `.specs/features/telemetry/design.md`
**Status**: In Progress

---

## Test Coverage Matrix

> Gerado a partir do código, das guidelines e da spec; confirmar antes do Execute.
>
> Guidelines encontradas: skill `rails-dev` (`references/logging.md`, `references/error-handling.md`), `.specs/STATE.md` (AD-007 RSpec, AD-009 comandos via compose), `.specs/LESSONS.md`.
>
> Lições confirmadas aplicadas: L-007 (cada ramo de falha com teste próprio: service ausente, vazio, inválido; escrita falha), L-009 (texto exato das mensagens de `warn` e `error`).
>
> Piso: `spec/jobs/*_spec.rb`, `spec/requests/*_spec.rb`.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Engine (`Telemetry`, subscribers, middleware) | unit | 1:1 com TEL-01..13; cada ramo de falha; linha lida do arquivo num diretório temporário | `spec/telemetry/*_spec.rb` | `docker compose run --rm -e RAILS_ENV=test web bundle exec rspec spec/telemetry` |
| Contexto de requisição e de job | request / job | `request_id` = `X-Request-Id`, `user_id` com e sem sessão, exceção de ação e de job uma vez | `spec/requests/telemetry_spec.rb`, `spec/jobs/telemetry_job_errors_spec.rb` | `docker compose run --rm -e RAILS_ENV=test web bundle exec rspec spec/requests/telemetry_spec.rb spec/jobs` |
| Config de pipeline e dashboard | unit (arquivo) | estrutura, labels, uid, títulos e consultas só com labels `service` e `name` | `spec/telemetry/*_config_spec.rb` | `docker compose run --rm -e RAILS_ENV=test web bundle exec rspec spec/telemetry` |
| Pilha no ar | manual (compose) | PIPE-01..07 e DASH-01..12 vistos no Grafana e consultados no Loki | `docker compose up` | ver "Live check" de T4 e T5 |

## Gate Check Commands

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | Tarefas só com engine ou config | `docker compose run --rm -e RAILS_ENV=test web bundle exec rspec spec/telemetry` |
| Full | Tarefas com request ou job spec | `docker compose run --rm -e RAILS_ENV=test web bundle exec rspec` |
| Build | Fim de fase | Full + `docker compose run --rm web bundle exec rubocop` + `docker compose run --rm web bin/brakeman --no-pager -q` |

---

## Execution Plan

### Phase 1: Engine

```
T1 → T2
T1 → T3
```

### Phase 2: Pipeline

```
T4
```

### Phase 3: Dashboard

```
T5
```

---

## Task Breakdown

### T1: Engine Telemetry e EventSubscriber

**What**: gem local `engines/telemetry` com `Telemetry::Engine`, `Telemetry.start`/`stop` e `Telemetry::EventSubscriber`, que escreve a linha JSON em `log/telemetry/<service>.jsonl`.
**Where**: `engines/telemetry/lib/telemetry/event_subscriber.rb`
**Depends on**: None
**Reuses**: `Rails.event.subscribe`, `ActiveSupport::ParameterFilter`, `ActiveSupport::JSON`
**Requirement**: TEL-01, TEL-02, TEL-03, TEL-04, TEL-11, TEL-12, TEL-13

**Tools**:

- MCP: NONE
- Skill: `rails-dev`

**Done when**:

- [x] Gemspec, `Telemetry::Engine`, `Telemetry.start(service:, dir:)`, `Telemetry.stop` e `EventSubscriber#emit` como no design; `Gemfile` e `Gemfile.lock` com `gem "telemetry", path: "engines/telemetry"`; `COPY engines ./engines` antes de `bundle install` no `Dockerfile` e no `Dockerfile.dev`
- [x] `spec/telemetry/event_subscriber_spec.rb` cobre: linha com exatamente as 7 chaves e `\n` no fim; `timestamp` `2026-10-21T14:03:07.123Z` a partir de um timestamp em ns fixo; `service`; `name`/`payload`/`tags`/`source_location` sem renomear; `context` com chave filtrada (`email`) vira `"[FILTERED]"`; payload com `password` chega `"[FILTERED]"` (via `Rails.event.notify`); diretório criado se ausente; arquivo apagado é recriado; escrita que lança `Errno::ENOSPC` não propaga, escreve `Rails.logger.error "Telemetry write failed: Errno::ENOSPC: No space left on device"` e não gera `error.reported`
- [x] `spec/telemetry/telemetry_spec.rb` cobre: `service` nil e `""` não criam diretório nem arquivo e não escrevem `warn`; `"Web-1"` não cria nada e escreve `warn "Telemetry disabled: invalid TELEMETRY_SERVICE=Web-1"` uma vez; `"web"` assina e escreve; `stop` remove a assinatura
- [x] `docker compose build web` passa
- [x] Emenda (2026-10-21, checagem ao vivo da T4): eventos só de debug não são escritos (`telemetry_spec.rb`, contexto de debug mode)
- [x] Gate check passes: `docker compose run --rm -e RAILS_ENV=test web bundle exec rspec spec/telemetry`

**Tests**: unit
**Gate**: quick

**Commit**: `feat(telemetry): add engine that writes Rails events as JSON lines`

---

### T2: ErrorSubscriber

**What**: `Telemetry::ErrorSubscriber`, que transforma cada report do `Rails.error` no evento `error.reported`, com `job_class`/`job_id` quando vem de job.
**Where**: `engines/telemetry/lib/telemetry/error_subscriber.rb`
**Depends on**: T1
**Reuses**: `Rails.error.subscribe`, `Rails.backtrace_cleaner`, `ActiveSupport::ExecutionContext[:job]`
**Requirement**: TEL-07, TEL-09, TEL-10

**Tools**:

- MCP: NONE
- Skill: `rails-dev`

**Done when**:

- [x] `Telemetry.start` também assina o `ErrorSubscriber`, e `stop` remove a assinatura
- [x] `spec/telemetry/error_subscriber_spec.rb` cobre: `Rails.error.report(e, handled: true)` gera `error.reported` com `exception_class`, `message`, `handled: true`, `severity: "warning"`, `source` informado; `handled: false` gera `severity: "error"`; backtrace com 30 linhas sai com 20, limpo pelo cleaner; erro sem backtrace sai com `[]`; sem job no contexto, não há `job_class` nem `job_id`; o mesmo erro reportado duas vezes gera uma linha
- [x] `spec/jobs/telemetry_job_errors_spec.rb` cobre: job que lança exceção gera exatamente uma `error.reported` com `handled: false`, `job_class` e `job_id` do job
- [x] Gate check passes: `docker compose run --rm -e RAILS_ENV=test web bundle exec rspec`

**Tests**: unit, job
**Gate**: full

**Commit**: `feat(telemetry): emit error.reported for every Rails.error report`

---

### T3: Contexto de requisição

**What**: middleware `Telemetry::RequestContext` (`request_id`) e `Current#session=` (`user_id`) no contexto do `Rails.event`.
**Where**: `engines/telemetry/lib/telemetry/request_context.rb`
**Depends on**: T1
**Reuses**: `ActionDispatch::RequestId`, `Current`
**Requirement**: TEL-05, TEL-06, TEL-08

**Tools**:

- MCP: NONE
- Skill: `rails-dev`

**Done when**:

- [x] Middleware inserido depois de `ActionDispatch::RequestId` pelo engine; `app/models/current.rb` põe `user_id` ao atribuir a sessão
- [x] `spec/requests/telemetry_spec.rb` (telemetria ligada num diretório temporário) cobre: `GET /transactions` logado escreve `action_controller.request_completed` com `context.request_id` igual ao `X-Request-Id` e `context.user_id` igual ao id do usuário da sessão (com outro usuário criado antes e depois); `GET /session/new` sem sessão não tem `user_id`; login (`POST /session`) já leva `user_id` na `request_completed`; uma ação que lança exceção gera exatamente uma `error.reported` com `handled: false` e o mesmo `request_id` da `request_completed`
- [x] Gate check passes: `docker compose run --rm -e RAILS_ENV=test web bundle exec rspec`

**Tests**: request
**Gate**: full

**Commit**: `feat(telemetry): tag request events with request and user ids`

---

### T4: Loki, Alloy e Grafana no compose

**What**: serviços `loki`, `alloy` e `grafana` no `compose.yaml`, `TELEMETRY_SERVICE` em `web` e `jobs`, e as configs de Loki, Alloy e datasource.
**Where**: `compose.yaml`
**Depends on**: None (Phase 1 concluída)
**Reuses**: convenção de tags exatas do `compose.yaml`
**Requirement**: PIPE-01, PIPE-02, PIPE-03, PIPE-04, PIPE-05, PIPE-06, PIPE-07

**Tools**:

- MCP: NONE
- Skill: NONE

**Done when**:

- [ ] `config/telemetry/loki.yaml`, `config/telemetry/config.alloy`, `config/telemetry/grafana/provisioning/datasources/loki.yaml`, `config/telemetry/grafana/provisioning/dashboards/dashboards.yaml` como no design; imagens `grafana/loki:3.7.9`, `grafana/alloy:v1.20.1`, `grafana/grafana:13.2.4`; só a porta `3001:3000` exposta
- [ ] `spec/telemetry/pipeline_config_spec.rb` cobre: `compose.yaml` tem os 3 serviços, as tags exatas, `TELEMETRY_SERVICE` `web`/`jobs`, só a porta 3001 publicada, volume de posições do Alloy; datasource uid `loki`, `isDefault`; env de acesso anônimo `Viewer`; `config.alloy` define labels só `service` e `name`, descarta `filename` e tem o fallback `unparsed`; `loki.yaml` desliga `discover_service_name`
- [ ] Live check: `docker compose up -d`; 3 páginas logado → `{service="web", name="action_controller.request_completed"}` devolve 3 linhas; `/loki/api/v1/labels` lista só `service` e `name` (além de `__stream_shard__` interno, se houver); linha `não json` escrita à mão aparece com `name="unparsed"`; `docker compose stop alloy`, navegar, `start alloy` → as linhas chegam; `docker compose stop loki` → app responde 200; Grafana anônimo abre sem login e sem botão de editar
- [ ] Gate check passes: `docker compose run --rm -e RAILS_ENV=test web bundle exec rspec spec/telemetry`

**Tests**: unit (arquivo), manual
**Gate**: quick

**Commit**: `feat(telemetry): ship telemetry lines to Loki and Grafana in compose`

---

### T5: Dashboard Financial Control

**What**: dashboard provisionado com as linhas "Desempenho", "Mais acessadas" e "Exceções".
**Where**: `config/telemetry/grafana/dashboards/financial-control.json`
**Depends on**: None (Phase 2 concluída)
**Reuses**: datasource uid `loki` (T4)
**Requirement**: DASH-01, DASH-02, DASH-03, DASH-04, DASH-05, DASH-06, DASH-07, DASH-08, DASH-09, DASH-10, DASH-11, DASH-12

**Tools**:

- MCP: NONE
- Skill: NONE

**Done when**:

- [ ] Dashboard JSON com uid `financial-control`, título "Financial Control", `time` `now-24h`..`now`, `refresh` `30s`, as 3 linhas na ordem e os 8 painéis com os títulos da spec
- [ ] `spec/telemetry/dashboard_config_spec.rb` cobre: uid, título, tempo e refresh; ordem das linhas; cada título de painel e tipo (`timeseries`, `table`, `bargauge`, `logs`) sob a linha certa; toda consulta usa o datasource uid `loki` e seletor de stream só com `service` e/ou `name`; "Ações mais lentas" e "Top 10 ações" limitam a 10
- [ ] Live check: com o compose no ar, navegar por 5 ações, forçar uma exceção numa ação e uma num `ImportJob`; nenhum painel mostra erro de consulta; "Top 10 ações" mostra as 5 ações; "Últimas exceções" mostra as 2 exceções uma vez cada, com classe, mensagem, backtrace e `request_id`/`job_id`; num intervalo sem dados (ex. 7 dias atrás) os painéis ficam vazios, sem erro
- [ ] Gate check passes: `docker compose run --rm -e RAILS_ENV=test web bundle exec rspec spec/telemetry`

**Tests**: unit (arquivo), manual
**Gate**: build

**Commit**: `feat(telemetry): provision the Financial Control Grafana dashboard`

---

## Diagram-Definition Cross-Check

| Task | Depends on (definition) | Diagram | Match |
| ---- | ----------------------- | ------- | ----- |
| T1 | None | início da Phase 1 | ✅ |
| T2 | T1 | T1 → T2 | ✅ |
| T3 | T1 | T1 → T3 | ✅ |
| T4 | None (Phase 1) | Phase 2 sozinha | ✅ |
| T5 | None (Phase 2) | Phase 3 sozinha | ✅ |

## Test Co-location Validation

| Task | Code Layer | Matrix Requires | Task Says | Status |
| ---- | ---------- | --------------- | --------- | ------ |
| T1 | engine | unit | unit | ✅ |
| T2 | engine + job | unit, job | unit, job | ✅ |
| T3 | middleware + request | request | request | ✅ |
| T4 | config + pilha | unit (arquivo), manual | unit (arquivo), manual | ✅ |
| T5 | config + pilha | unit (arquivo), manual | unit (arquivo), manual | ✅ |
