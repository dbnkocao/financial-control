# Telemetry Design

**Spec**: `.specs/features/telemetry/spec.md`
**Status**: Approved (abordagem escolhida na discovery `.design/monitoramento-grafana.md`, confirmada por Daniel em 2026-10-21)

---

## Architecture Overview

```mermaid
graph LR
  subgraph web/jobs container
    R[Rails nativos<br/>request_completed, active_job.completed] --> EV[Rails.event]
    ERR[Rails.error] --> ES[Telemetry::ErrorSubscriber]
    ES -->|notify error.reported| EV
    MW[Telemetry::RequestContext<br/>middleware] -->|set_context request_id| EV
    CUR[Current#session=] -->|set_context user_id| EV
    EV --> JS[Telemetry::EventSubscriber]
    JS -->|append| F[(log/telemetry/&lt;service&gt;.jsonl)]
  end
  F -->|bind mount ro| A[alloy<br/>local.file_match → loki.source.file → loki.process]
  A --> L[loki]
  G[grafana :3001] --> L
```

Fatos conferidos no código do Rails 8.1.4 e do Solid Queue 1.7.0 (gems no volume `bundle`):

- `ActionController::StructuredEventSubscriber` emite `action_controller.request_completed` com `controller`, `action`, `status`, `duration_ms`, `gc_time_ms`, `view_runtime`, `db_runtime`, `queries_count`. O path não vem (KD7).
- `ActiveJob::StructuredEventSubscriber` emite `active_job.completed` com `job_class`, `job_id`, `queue`, `adapter`, `aborted`, `duration` (ms) e, se falhou, `exception_class`, `exception_message` e `exception_backtrace`.
- Exceção de ação: `ActionDispatch::Executor` reporta ao `Rails.error` (`handled: false`, `source: "application.action_dispatch"`) antes de `to_complete`, então o contexto do evento ainda está lá.
- Exceção de job: o callback `around execute` do Active Job (`app.reloader.wrap`) reporta primeiro. O wrap do Solid Queue e o `on_thread_error` reportam a mesma exceção depois, mas `ErrorReporter#report` descarta o segundo report (`@__rails_error_reported`). Resultado: uma ocorrência (TEL-09). O job está em `ActiveSupport::ExecutionContext[:job]` e chega ao subscriber em `context[:job]`.
- `Rails.event` limpa o contexto em `executor.to_complete`. `set_context` faz merge.
- Se `subscriber.emit` lança exceção, o `EventReporter` a reporta ao `Rails.error` com `handled: true`. Como o `ErrorSubscriber` reemite como evento, uma escrita que falha geraria recursão infinita. Por isso `EventSubscriber#emit` resgata tudo dentro de si (KD5, TEL-12).
- Em development, `Rails.event.debug_mode = true`, então eventos `debug_only` (`active_record.sql`, `action_view.render_template`, `render_partial`, `render_layout`) também são emitidos e escritos (ver Risks).

---

## Code Reuse Analysis

| Component | Location | How to Use |
| --------- | -------- | ---------- |
| `Rails.event` / `ActiveSupport::EventReporter` | Rails 8.1.4 | `subscribe(subscriber)` com `#emit(event)`; payload já filtrado por `filter_parameters` |
| `Rails.error` / `ActiveSupport::ErrorReporter` | Rails 8.1.4 | `subscribe(subscriber)` com `#report(error, handled:, severity:, context:, source:)`; dedup nativo |
| `ActiveSupport::ParameterFilter` | Rails | filtra `context` (TEL-13), com `Rails.application.config.filter_parameters` |
| `Rails.backtrace_cleaner` | Rails | limpa o backtrace de `error.reported` |
| `Current` | `app/models/current.rb` | `session=` passa a pôr `user_id` no contexto (TEL-06) |
| `ActiveSupport::EventReporter::TestHelper` | Rails | `assert_event_reported` nos specs que não leem arquivo |
| Entry point dev | `bin/docker-entrypoint-dev` | já roda `bundle install` se faltar gem |

### Integration Points

| System | Integration Method |
| ------ | ------------------ |
| Gemfile | `gem "telemetry", path: "engines/telemetry"` |
| `Dockerfile` e `Dockerfile.dev` | `COPY engines ./engines` antes de `bundle install`, senão o build quebra por falta do gemspec |
| `compose.yaml` | `TELEMETRY_SERVICE` em `web` e `jobs`; serviços `loki`, `alloy`, `grafana`; volumes `loki_data`, `alloy_data`, `grafana_data` |
| Middleware | `Telemetry::RequestContext` inserido depois de `ActionDispatch::RequestId` pelo engine |

---

## Components

### Telemetry (gem local `engines/telemetry`)

- **Purpose**: liga os subscribers quando o processo declara um `service`.
- **Location**: `engines/telemetry/telemetry.gemspec`, `engines/telemetry/lib/telemetry.rb`, `engines/telemetry/lib/telemetry/engine.rb`
- **Interfaces**:
  - `Telemetry.start(service:, dir:) -> Telemetry::EventSubscriber | nil`: valida `service` (`^[a-z][a-z0-9_]*$`), assina `Rails.event` e `Rails.error`, devolve o subscriber; `nil` se ausente, vazio ou inválido (com `warn` no inválido).
  - `Telemetry.stop`: remove as assinaturas (usado nos specs).
  - `Telemetry::Engine` (Rails::Engine): `initializer` chama `Telemetry.start(service: ENV["TELEMETRY_SERVICE"], dir: Rails.root.join("log/telemetry"))` em `config.after_initialize`; adiciona o middleware.
- **Dependencies**: `rails >= 8.1`.

### Telemetry::EventSubscriber

- **Purpose**: serializa um evento do `Rails.event` numa linha JSON e a acrescenta ao arquivo do processo.
- **Location**: `engines/telemetry/lib/telemetry/event_subscriber.rb`
- **Interfaces**:
  - `initialize(service:, path:)`
  - `emit(event)`: monta `{timestamp, service, name, payload, context, tags, source_location}`, filtra `context`, escreve com `ActiveSupport::JSON.encode` + `"\n"` em append (abre o arquivo a cada escrita, com `Mutex`: recria o arquivo apagado). Resgata `StandardError` e escreve `Rails.logger.error "Telemetry write failed: <classe>: <mensagem>"`.
- **Reuses**: `ActiveSupport::ParameterFilter`, `ActiveSupport::JSON`.

### Telemetry::ErrorSubscriber

- **Purpose**: transforma cada report do `Rails.error` no evento `error.reported`.
- **Location**: `engines/telemetry/lib/telemetry/error_subscriber.rb`
- **Interfaces**:
  - `report(error, handled:, severity:, context:, source:)`: `Rails.event.notify("error.reported", exception_class:, message:, backtrace: (cleaner.clean(error.backtrace || [])).first(20), handled:, severity: severity.to_s, source:, job_class:, job_id:)`. Os dois últimos só quando `context[:job]` existe.

### Telemetry::RequestContext (Rack middleware)

- **Purpose**: põe `request_id` no contexto antes de qualquer evento da requisição.
- **Location**: `engines/telemetry/lib/telemetry/request_context.rb`
- **Interfaces**: `call(env)` → `Rails.event.set_context(request_id: env["action_dispatch.request_id"])` e segue. Instalado sempre, inclusive em teste. Sem subscriber, o custo é nulo.

### Current (app)

- **Change**: `def session=(value)` chama `super` e, quando há sessão, `Rails.event.set_context(user_id: value.user_id)`.

### Pipeline (config)

- `config/telemetry/loki.yaml`: single binary, `auth_enabled: false`, filesystem em `/loki`, `limits_config.discover_service_name: []` (impede o label automático `service_name`, KD3).
- `config/telemetry/config.alloy`:
  - `local.file_match` em `/var/log/telemetry/*.jsonl`
  - `discovery.relabel`, que tira `service` de `__path__` (regex `.*/([^/]+)\.jsonl`)
  - `loki.source.file`, que envia para `loki.process`
  - `stage.json`, que extrai `name` e `timestamp`
  - `stage.template`, em que `name` vazio vira `unparsed`
  - `stage.labels` com `name`
  - `stage.timestamp` com `RFC3339Nano`
  - `stage.label_drop` de `filename`
  - `loki.write` para `http://loki:3100/loki/api/v1/push`, com `max_backoff_retries = 0` (retenta sem limite) e `max_backoff_period = "30s"`, para não descartar linhas numa queda longa do Loki (PIPE-04)
  - As posições ficam em `--storage.path=/var/lib/alloy/data`, no volume `alloy_data`.
- `config/telemetry/grafana/provisioning/datasources/loki.yaml`: datasource `Loki`, uid `loki`, `isDefault: true`.
- `config/telemetry/grafana/provisioning/dashboards/dashboards.yaml`: provider apontando para `/var/lib/grafana/dashboards`.
- `config/telemetry/grafana/dashboards/financial-control.json`: o dashboard.
- Grafana: `GF_AUTH_ANONYMOUS_ENABLED=true`, `GF_AUTH_ANONYMOUS_ORG_ROLE=Viewer`, admin padrão `admin`/`admin`, porta `3001:3000`.
- Imagens: `grafana/loki:3.7.9`, `grafana/alloy:v1.20.1`, `grafana/grafana:13.2.4` (tags conferidas no Docker Hub em 2026-10-21; Alloy fica na 1.20 porque a 1.21 saiu há 2 dias).

### Dashboard (consultas LogQL)

A base de toda consulta de requisição é `{service="web", name="action_controller.request_completed"} | json | label_format route="{{.payload_controller}}#{{.payload_action}}"`. O `| json` achata objetos aninhados com `_`: `payload_duration_ms`, `context_request_id`.

| Panel | Query shape |
| ----- | ----------- |
| Latência por ação (p50/p95) | `quantile_over_time(0.95, <base> \| unwrap payload_duration_ms [$__interval]) by (route)`, mais o mesmo com 0.5 |
| Ações mais lentas | instant: p95 `[$__range]` by route + `count_over_time` + `avg_over_time(unwrap payload_db_runtime)`, unidos por transformação "join by field" e `topk`/sort por p95, limite 10 |
| Duração de jobs (p95) | `quantile_over_time(0.95, {name="active_job.completed"} \| json \| unwrap payload_duration [$__interval]) by (payload_job_class)` |
| Top 10 ações | instant: `topk(10, sum by (route) (count_over_time(<base> [$__range])))`, bar gauge |
| Requisições por minuto | `sum(rate(<base> [$__interval])) * 60`, unidade `reqpm`: média por minuto em cada ponto, sem perder requisições entre pontos (DASH-07) |
| Status HTTP | `sum by (status_class) (count_over_time(<base> \| label_format status_class=...[$__range]))`, com `2xx`..`5xx` derivado do primeiro dígito de `payload_status`, seguido de `or label_replace(vector(0), "status_class", "Nxx", "", "")` para cada classe: uma classe sem requisições aparece com 0, inclusive num intervalo vazio (DASH-08; exceção registrada em DASH-12). O Grafana 13 entrega a consulta instantânea como tabela, então o painel mostra uma barra por linha (`reduceOptions.values: true`), em ordem de `status_class` |
| Exceções por classe | `sum by (payload_exception_class, payload_handled) (count_over_time({name="error.reported"} \| json [$__interval]))` |
| Últimas exceções | logs panel `{name="error.reported"} \| json \| line_format "<exception_class>: <message> req=<request_id> job=<job_id> user=<user_id>\n<backtrace>"`, ordem descendente |

A sintaxe exata de cada consulta é verificada contra o Loki no ar durante a T5, não só lida.

---

## Error Handling Strategy

| Error Scenario | Handling | User Impact |
| -------------- | -------- | ----------- |
| Escrita do `.jsonl` falha | `EventSubscriber#emit` resgata e escreve `Rails.logger.error`; nada vai ao `Rails.error` | nenhum |
| `TELEMETRY_SERVICE` inválido | `Telemetry.start` devolve `nil` e escreve `warn` | telemetria desligada |
| Loki fora do ar | o Alloy retenta; o app não fala com o Loki | nenhum no app |
| Linha não JSON | `name="unparsed"` | aparece em Explore |

---

## Risks & Concerns

| Concern | Risk | Mitigation |
| ------- | ---- | ---------- |
| Eventos debug em dev (`active_record.sql`, render de partial) | dezenas de linhas por página; o arquivo cresce sem rotação | aceito pela spec ("todo evento"); os painéis filtram por `name`, então o volume não afeta as consultas; apagar `log/telemetry/*.jsonl` zera. Se incomodar, o filtro por nome é uma linha no `subscribe` |
| Recursão `emit` → `Rails.error` → `error.reported` → `emit` | stack overflow numa falha de disco | `emit` resgata tudo (TEL-12), com spec que força a falha |
| Build do Docker com gem `path:` | `bundle install` quebra sem `engines/` copiado | `COPY engines ./engines` nos dois Dockerfiles; a T1 verifica com `docker compose build web` |
| `ExecutionContext[:job]` em `context` | objeto não primitivo no payload | o `ErrorSubscriber` extrai só `job_class` e `job_id` |
| Mensagem de exceção pode ter dado pessoal | o texto vai para o Loki | dev, um usuário; fora do escopo da spec |
| CI dispara em `main` e o branch é `master` | nada roda no CI | já registrado no Handoff; fora do escopo |

---

## Tech Decisions (only non-obvious ones)

| Decision | Choice | Rationale |
| -------- | ------ | --------- |
| Abrir arquivo a cada linha | `File.open(path, "a")` por escrita, com `Mutex` | recria o arquivo apagado (edge case); custo irrelevante em dev |
| Specs do engine | em `spec/telemetry/` e `spec/requests/telemetry_spec.rb`, na suíte do app | design, default 1 |
| Specs de pipeline e dashboard | leem YAML, `config.alloy` e JSON e verificam estrutura e labels; o comportamento é verificado no compose | LogQL e Alloy não rodam no RSpec |
| `user_id` em `Current#session=` | um ponto só cobre `resume_session` e `start_new_session_for` | KD default 3 |
