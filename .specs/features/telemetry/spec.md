# Telemetry Specification

Implementa `.design/monitoramento-grafana.md` (Key decisions 1–7, slices Telemetry, Log pipeline e Dashboard). Só ambiente de desenvolvimento (`compose.yaml`).

## Problem Statement

Hoje, responder "qual ação é lenta", "o que é mais acessado" ou "que exceção o import lançou" exige ler `log/development.log` em texto livre ou abrir o Mission Control Jobs, que não mostra latência nem acesso. O monitoramento foi conteúdo da pós, e Daniel quer demonstrá-lo e experimentar o Grafana antes da entrega de 2026-10-23.

## Goals

- [ ] Depois de `docker compose up` num clone limpo, o dashboard "Financial Control" já existe em `http://localhost:3001` sem nenhum clique de configuração.
- [ ] Pelo dashboard, Daniel responde: a ação com o maior p95, as 10 ações mais acessadas e as exceções das últimas 24h, com classe e backtrace.
- [ ] Uma exceção lançada numa ação ou num `ImportJob` aparece exatamente uma vez no painel de exceções em até 1 minuto.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Produção/Kamal | o app nunca foi publicado; o engine fica desligado fora do compose (design KD6) |
| Métricas (Prometheus) e traces (Tempo/OpenTelemetry) | os três painéis saem de logs (design Shape) |
| Alertas | um usuário em dev, ninguém de plantão |
| Eventos de domínio (`Rails.event.notify` em models) | não pedido; a trilha fica pronta para eles |
| Erros de JavaScript no navegador | não pedido |
| Linhas de `Rails.logger` em texto livre na trilha | continuam só em `log/development.log` (design KD1) |
| Rotação do arquivo `.jsonl` | dev; apagar o arquivo basta (design, default 2 da slice Telemetry) |
| Filtrar ações internas (`Rails::HealthController`, Mission Control) dos painéis | design, default 1 da slice Dashboard |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Como o processo declara o `service` | variável de ambiente `TELEMETRY_SERVICE` (`web` no serviço `web`, `jobs` no serviço `jobs` do compose) | design KD6; o compose é o único lugar que liga a telemetria | y |
| `TELEMETRY_SERVICE` em `RAILS_ENV=test` | ignorado; os specs ligam a telemetria por exemplo, num diretório temporário | o compose aplica a variável também a `docker compose run web rspec`, e a suíte não pode escrever em `log/telemetry/` | y |
| Valor de `TELEMETRY_SERVICE` fora de `^[a-z][a-z0-9_]*$` | engine desligado e uma linha `Rails.logger.warn` "Telemetry disabled: invalid TELEMETRY_SERVICE=<valor>" | o valor vira nome de arquivo e label; vazio também desliga, sem aviso | y |
| Arquivo de saída | `log/telemetry/<service>.jsonl`, diretório criado se não existe, escrita em append | design, default 2 da slice Telemetry | y |
| Eventos escritos | todo evento recebido pelo `Rails.event`, sem filtro por nome, exceto os só de debug: o engine desliga `Rails.event.debug_mode` ao ligar e o restaura no `stop` | KD2: um evento nativo novo aparece sem mexer no engine; medido ao vivo em 2026-10-21, o polling do Solid Queue gerava ~200 linhas/min de SQL debug com o app parado (~170 MB/dia). Daniel escolheu ignorar | y |
| `timestamp` | ISO 8601 UTC com milissegundos, ex. `2026-10-21T14:03:07.123Z`, a partir do timestamp do evento | KD2 | y |
| `source_location` | objeto `{filepath, lineno, label}` como o Rails entrega, ou `null` | KD2; nomes do Rails, sem renomear | y |
| `context.request_id` | igual ao header `X-Request-Id` da resposta, posto pelo engine antes de qualquer evento da requisição | design, default 3 da slice Telemetry | y |
| `context.user_id` | id do usuário de `Current.session`, posto pelo app quando a sessão é retomada ou criada; ausente sem sessão | design, default 3 da slice Telemetry | y |
| Payload de `error.reported` | `exception_class`, `message`, `backtrace` (array, limpo pelo `Rails.backtrace_cleaner`, no máximo 20 linhas), `handled`, `severity` (`"error"` \| `"warning"` \| `"info"`), `source` | KD4 | y |
| Erro dentro de job | `error.reported` também leva `job_class` e `job_id` (do contexto de execução do Rails) | dashboard precisa ligar exceção a job (slice Dashboard) | y |
| Exceção reportada duas vezes no mesmo processo | o Rails já descarta o segundo report da mesma exceção; o engine não deduplica | conferido em `ActiveSupport::ErrorReporter#report` (8.1.4) | y |
| Falha ao escrever a linha | a exceção de escrita é engolida pelo subscriber, que escreve uma linha `Rails.logger.error` "Telemetry write failed: <classe>: <mensagem>"; nada é reportado ao `Rails.error` | KD5: impede o laço subscriber → `Rails.error` → `error.reported` → subscriber | y |
| Labels no Loki | exatamente `service` e `name`; a detecção automática de `service_name` do Loki é desligada e o label `filename` do Alloy é descartado | KD3 | y |
| Linha que não é JSON | enviada com `service` do nome do arquivo e `name="unparsed"` | slice Log pipeline | y |
| Acesso ao Grafana | anônimo com papel `Viewer`; login `admin`/`admin` para editar | design, default 1 da slice Log pipeline | y |
| Portas no host | só o Grafana (`${GRAFANA_PORT:-3001}:3000`); Loki e Alloy ficam na rede interna do compose | nada além do Grafana precisa ser acessado do host; `GRAFANA_PORT` existe porque a 3001 já estava em uso por outro projeto na máquina de Daniel | y |
| Versões de imagem | tag exata para `grafana/loki`, `grafana/alloy` e `grafana/grafana`, conferida no Docker Hub na implementação | convenção do `compose.yaml` (`postgres:17`) | y |
| Intervalo padrão do dashboard | últimas 24 horas, atualização a cada 30 s | o Goal fala em "últimas 24h" | y |
| "Status HTTP" sem requisições numa classe ou no intervalo | a classe aparece com 0 (as quatro barras sempre presentes), inclusive num intervalo vazio | DASH-08 pede sempre as quatro classes; decisão de Daniel em 2026-10-22, após o Verifier apontar o conflito com DASH-12 | y |
| Labels no Loki × metadados estruturados | PIPE-06 conta só labels de índice (`/loki/api/v1/labels`); `detected_level`, que o Loki anexa como metadado estruturado, fica permitido | decisão de Daniel em 2026-10-22, após o Verifier apontar a ambiguidade | y |
| "Requisições por minuto" | média por minuto em cada intervalo do gráfico (`rate` × 60 sobre `$__interval`), não a contagem de uma janela de 1 minuto amostrada | com amostragem, requisições entre pontos sumiam do gráfico em 24h; decisão de Daniel em 2026-10-22 | y |
| Loki fora do ar por muito tempo | o Alloy retenta sem limite (`max_backoff_retries = 0`, no máximo 30 s entre tentativas); enquanto isso as linhas esperam no arquivo | com o padrão (10 tentativas, ~6 min) o Alloy descartava linhas numa queda longa; achado do Verifier na rodada 5, decisão de Daniel em 2026-10-22 | y |
| Nome da ação nos painéis | `<controller>#<action>` como o Rails entrega, ex. `TransactionsController#index` | KD7 | y |
| Como testar dashboard e pipeline | spec RSpec que lê os arquivos provisionados (JSON e YAML) e verifica estrutura e consultas; o comportamento ao vivo é verificado subindo o compose | LogQL não roda na suíte | y |

**Open questions:** none - all resolved or logged above.

### Implicit-requirement dimensions

| Dimension | Resolution |
| --------- | ---------- |
| Input validation & bounds | TEL-11 (`TELEMETRY_SERVICE` inválido), TEL-07 (backtrace ≤ 20 linhas) |
| Failure / partial-failure states | TEL-12 (escrita falha), PIPE-04 (Loki fora), PIPE-05 (linha inválida) |
| Idempotency / retry / duplicate handling | TEL-08/TEL-09 (uma ocorrência por exceção), PIPE-03 (Alloy retoma da posição) |
| Auth boundaries & rate limits | TEL-13 (campos filtrados), PIPE-06 (Grafana anônimo só leitura); rate limit N/A because dev, um usuário |
| Concurrency / ordering | TEL-01 (um arquivo por processo, nunca dois processos no mesmo arquivo); ordenação N/A because o Loki ordena por `timestamp` |
| Data lifecycle / expiry | N/A because dev; arquivo sem rotação e retenção padrão do Loki (Out of Scope) |
| Observability | é a própria feature |
| External-dependency failure | PIPE-04 (Loki fora do ar), PIPE-03 (Alloy parado) |
| State-transition integrity | N/A because não há estado persistido no app |

---

## User Stories

### P1: Engine que escreve eventos e exceções em JSON ⭐ MVP

**User Story**: Como desenvolvedor, quero que todo evento estruturado e toda exceção do Rails saiam num formato JSON único por processo, para que qualquer ferramenta leia sem parsear texto livre.

**Why P1**: sem a linha JSON, nada chega ao Grafana; o formato é a porta do design (KD2).

**Acceptance Criteria**:

1. WHERE `TELEMETRY_SERVICE` tem um valor válido the system SHALL acrescentar uma linha JSON por evento recebido pelo `Rails.event`, exceto os emitidos só em modo debug (`Rails.event.debug`, como `active_record.sql` e `action_view.render_*`), ao arquivo `log/telemetry/<TELEMETRY_SERVICE>.jsonl`, criando o diretório se ele não existe.
2. The system SHALL escrever cada linha como um objeto JSON com exatamente as chaves `timestamp`, `service`, `name`, `payload`, `context`, `tags` e `source_location`, terminado por `\n`.
3. The system SHALL escrever `timestamp` em ISO 8601 UTC com 3 casas de milissegundo e sufixo `Z` (ex. `2026-10-21T14:03:07.123Z`), e `service` igual ao valor de `TELEMETRY_SERVICE`.
4. The system SHALL escrever `name`, `payload`, `tags` e `source_location` com os nomes e valores entregues pelo `Rails.event`, sem renomear chaves.
5. WHEN uma requisição termina THEN the system SHALL escrever a linha `action_controller.request_completed` com `context.request_id` igual ao header `X-Request-Id` da resposta.
6. WHILE a requisição tem sessão autenticada the system SHALL escrever `context.user_id` igual ao id do usuário da sessão nas linhas emitidas depois da autenticação; IF não há sessão THEN the system SHALL omitir a chave `user_id` de `context`.
7. WHEN `Rails.error` recebe um report THEN the system SHALL escrever uma linha `error.reported` cujo `payload` tem `exception_class` (nome da classe), `message`, `backtrace` (array limpo pelo `Rails.backtrace_cleaner`, no máximo 20 itens), `handled`, `severity` e `source` como recebidos pelo `Rails.error`.
8. WHEN uma exceção não tratada escapa de uma ação THEN the system SHALL escrever exatamente uma linha `error.reported` com `handled: false` e `severity: "error"`, com o mesmo `context.request_id` da linha `action_controller.request_completed` daquela requisição.
9. WHEN um job lança exceção THEN the system SHALL escrever exatamente uma linha `error.reported` com `handled: false`, `payload.job_class` igual à classe do job e `payload.job_id` igual ao `job_id` do job.
10. WHEN o app chama `Rails.error.report(e, handled: true)` THEN the system SHALL escrever uma linha `error.reported` com `handled: true` e `severity: "warning"`.
11. IF `TELEMETRY_SERVICE` está ausente ou vazio THEN the system SHALL não criar `log/telemetry/` nem escrever arquivo algum; IF o valor não casa `^[a-z][a-z0-9_]*$` THEN the system SHALL não escrever arquivo e SHALL registrar uma vez `Rails.logger.warn` "Telemetry disabled: invalid TELEMETRY_SERVICE=<valor>".
12. IF escrever a linha lança exceção THEN the system SHALL concluir a requisição ou o job com o mesmo resultado que teria sem telemetria, SHALL registrar `Rails.logger.error` "Telemetry write failed: <classe>: <mensagem>" e SHALL não emitir `error.reported` para essa falha.
13. The system SHALL escrever como `"[FILTERED]"` todo valor de `payload` e de `context` cuja chave casa `Rails.application.config.filter_parameters`.

**Independent Test**: com `TELEMETRY_SERVICE=web`, um spec de request faz `GET /transactions` logado e lê `log/telemetry/web.jsonl` (redirecionado para um diretório temporário no spec), encontrando a linha `action_controller.request_completed` com `controller`, `action`, `status`, `duration_ms`, `context.request_id` e `context.user_id`.

---

### P1: Loki, Alloy e Grafana no compose ⭐ MVP

**User Story**: Como desenvolvedor, quero que `docker compose up` suba a pilha de logs pronta, para ver os eventos no Grafana sem configurar nada à mão.

**Why P1**: sem o pipeline, as linhas ficam só no disco.

**Acceptance Criteria**:

1. WHEN `docker compose up` roda num clone limpo THEN the system SHALL subir os serviços `loki`, `alloy` e `grafana`, com o Grafana em `http://localhost:3001` e os serviços `web` e `jobs` com `TELEMETRY_SERVICE` `web` e `jobs`.
2. WHEN o Grafana sobe THEN the system SHALL ter provisionado o datasource `Loki` (uid `loki`, padrão) apontando para o serviço `loki`, sem configuração manual.
3. WHEN o Alloy reinicia THEN the system SHALL retomar cada arquivo `log/telemetry/*.jsonl` da última posição gravada (persistida em volume), enviando ao Loki as linhas escritas enquanto ele esteve parado.
4. IF o Loki está fora do ar THEN the system SHALL manter `web` e `jobs` respondendo normalmente, e o Alloy SHALL reenviar as linhas quando o Loki volta.
5. IF uma linha do arquivo não é JSON válido THEN the system SHALL enviá-la ao Loki com `service` igual ao nome do arquivo sem extensão e `name` igual a `"unparsed"`.
6. The system SHALL indexar cada linha no Loki com exatamente os labels de índice `service` (nome do arquivo sem extensão) e `name` (campo `name` da linha, ou `"unparsed"`); metadados estruturados que o próprio Loki anexa (ex. `detected_level`) não contam como label.
7. WHEN alguém abre o Grafana sem login THEN the system SHALL permitir ver dashboards com papel `Viewer`; WHEN entra com `admin`/`admin` THEN the system SHALL permitir editar.

**Independent Test**: `docker compose up`, navegar logado por 3 páginas e, em Explore no Grafana, a consulta `{service="web", name="action_controller.request_completed"}` devolve as 3 requisições.

---

### P1: Dashboard "Financial Control" ⭐ MVP

**User Story**: Como Daniel, quero um dashboard pronto com desempenho, ações mais acessadas e exceções, para responder as três perguntas sem escrever consulta.

**Why P1**: é a pergunta que motivou a feature.

**Acceptance Criteria**:

1. WHEN o Grafana sobe THEN the system SHALL ter provisionado, a partir de um arquivo JSON no repositório, o dashboard "Financial Control" (uid `financial-control`) com intervalo padrão `now-24h` até `now` e atualização a cada `30s`.
2. The system SHALL organizar o dashboard em três linhas, nesta ordem: "Desempenho", "Mais acessadas" e "Exceções".
3. The system SHALL mostrar em "Desempenho" o painel de série temporal "Latência por ação (p50/p95)" com p50 e p95 de `duration_ms` de `action_controller.request_completed`, uma série por `<controller>#<action>`.
4. The system SHALL mostrar em "Desempenho" a tabela "Ações mais lentas" com as 10 ações de maior p95 de `duration_ms` no intervalo, em ordem decrescente de p95, com as colunas "Ação", "p95 (ms)", "Requisições" e "DB médio (ms)" (média de `db_runtime`).
5. The system SHALL mostrar em "Desempenho" o painel de série temporal "Duração de jobs (p95)" com p95 de `duration` de `active_job.completed`, uma série por `job_class`.
6. The system SHALL mostrar em "Mais acessadas" o painel "Top 10 ações" com as 10 ações `<controller>#<action>` de maior contagem de `action_controller.request_completed` no intervalo, em ordem decrescente.
7. The system SHALL mostrar em "Mais acessadas" o painel de série temporal "Requisições por minuto" com a média de requisições por minuto de `action_controller.request_completed` em cada intervalo do gráfico, contando toda requisição do período em algum ponto, em qualquer zoom.
8. The system SHALL mostrar em "Mais acessadas" o painel "Status HTTP" com a contagem de `action_controller.request_completed` agrupada em `2xx`, `3xx`, `4xx` e `5xx`.
9. The system SHALL mostrar em "Exceções" o painel de série temporal "Exceções por classe" com a contagem de `error.reported` por `exception_class` e `handled` em cada intervalo do gráfico, contando toda exceção do período em algum ponto, em qualquer zoom.
10. The system SHALL mostrar em "Exceções" o painel de logs "Últimas exceções" com as linhas `error.reported` do intervalo, mais recentes primeiro, exibindo `exception_class`, `message`, `backtrace`, `context.request_id`, `job_id` e `context.user_id`.
11. The system SHALL consultar o Loki em todos os painéis só pelos labels `service` e `name`, extraindo os demais campos do corpo JSON.
12. IF não há dados no intervalo THEN the system SHALL mostrar cada painel vazio no estado padrão do Grafana, sem erro de consulta, exceto "Status HTTP", que SHALL mostrar 0 nas quatro classes (DASH-08).

**Independent Test**: com o compose no ar, navegar por 5 ações, forçar uma exceção numa ação e uma num `ImportJob`; o dashboard mostra as 5 ações no "Top 10", a latência das mesmas e as 2 exceções em "Últimas exceções".

---

## Edge Cases

- IF dois processos (`web` e `jobs`) escrevem ao mesmo tempo THEN cada um SHALL escrever só no próprio arquivo (TEL-01).
- IF o arquivo `.jsonl` é apagado com o app no ar THEN o engine SHALL recriá-lo na próxima linha.
- WHEN uma exceção acontece fora de requisição e de job (console, rake) com `TELEMETRY_SERVICE` ausente THEN nada é escrito (TEL-11).

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| TEL-01 | P1 engine: arquivo por processo | T1 | Implementing |
| TEL-02 | P1 engine: chaves da linha | T1 | Implementing |
| TEL-03 | P1 engine: timestamp e service | T1 | Implementing |
| TEL-04 | P1 engine: nomes do Rails | T1 | Implementing |
| TEL-05 | P1 engine: request_id | T3 | Implementing |
| TEL-06 | P1 engine: user_id | T3 | Implementing |
| TEL-07 | P1 engine: payload de error.reported | T2 | Implementing |
| TEL-08 | P1 engine: exceção de ação uma vez | T3 | Implementing |
| TEL-09 | P1 engine: exceção de job uma vez | T2 | Implementing |
| TEL-10 | P1 engine: erro tratado | T2 | Implementing |
| TEL-11 | P1 engine: desligado sem service | T1 | Implementing |
| TEL-12 | P1 engine: falha de escrita sem laço | T1 | Implementing |
| TEL-13 | P1 engine: campos filtrados | T1 | Implementing |
| PIPE-01 | P1 pipeline: serviços no compose | T4 | Implementing |
| PIPE-02 | P1 pipeline: datasource provisionado | T4 | Implementing |
| PIPE-03 | P1 pipeline: Alloy retoma posição | T4 | Implementing |
| PIPE-04 | P1 pipeline: Loki fora do ar | T4 | Implementing |
| PIPE-05 | P1 pipeline: linha inválida | T4 | Implementing |
| PIPE-06 | P1 pipeline: labels service e name | T4 | Implementing |
| PIPE-07 | P1 pipeline: acesso ao Grafana | T4 | Implementing |
| DASH-01 | P1 dashboard: provisionado | T5 | Implementing |
| DASH-02 | P1 dashboard: três linhas | T5 | Implementing |
| DASH-03 | P1 dashboard: latência por ação | T5 | Implementing |
| DASH-04 | P1 dashboard: ações mais lentas | T5 | Implementing |
| DASH-05 | P1 dashboard: duração de jobs | T5 | Implementing |
| DASH-06 | P1 dashboard: top 10 ações | T5 | Implementing |
| DASH-07 | P1 dashboard: requisições por minuto | T5 | Implementing |
| DASH-08 | P1 dashboard: status HTTP | T5 | Implementing |
| DASH-09 | P1 dashboard: exceções por classe | T5 | Implementing |
| DASH-10 | P1 dashboard: últimas exceções | T5 | Implementing |
| DASH-11 | P1 dashboard: só labels service e name | T5 | Implementing |
| DASH-12 | P1 dashboard: sem dados | T5 | Implementing |

**Coverage:** 32 total, 32 mapped to tasks, 0 unmapped

---

## Success Criteria

- [ ] Clone limpo + `docker compose up` → dashboard "Financial Control" em `http://localhost:3001` sem configuração manual.
- [ ] Uma exceção numa ação e uma num `ImportJob` aparecem cada uma exatamente uma vez em "Últimas exceções" em até 1 minuto.
- [ ] `bundle exec rspec` verde, sem nenhum arquivo criado em `log/telemetry/` pela suíte.
