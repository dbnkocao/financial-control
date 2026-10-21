# Monitoramento com Grafana

> Plan from this document. Each slice below carries its own shape - copy it, do not re-derive it.
> Status: confirmed by Daniel, 2026-10-21

## Situation

- Project: em construção ativa. É o projeto de conclusão da pós (`controle-de-gastos.md`), com um usuário, nunca publicado (`config/deploy.yml` ainda tem IP de exemplo), e só roda em `compose.yaml` de desenvolvimento.
- Decision: comprometida por Daniel em 2026-10-21. Entra antes do prazo de 2026-10-23, à frente do CI/deploy que o `STATE.md` dava como próximo passo. Monitoramento foi conteúdo do curso, e o objetivo declarado é experimentar o Grafana.
- In flight: copia a convenção de log do projeto (Rails 8.1 com `Rails.event` para eventos estruturados e `Rails.error` para exceções, sem Lograge e sem wrapper de logger). O logger de texto atual (`TaggedLogging` com `request_id` em produção, `log/development.log` em dev) continua como está.
- At stake: baixo. Só dev, nada migra, e remover é tirar três serviços do compose e uma linha do Gemfile. O custo real de errar é o prazo de 2 dias.

## Problem

É construção, não dor: com um usuário em dev não há incidente acontecendo hoje. A peça foi pedida para demonstrar observabilidade na banca e para Daniel aprender o Grafana. Hoje, responder "qual ação é lenta", "o que é mais usado" ou "que exceção o import lançou" exige ler `log/development.log` em texto livre ou abrir o Mission Control Jobs, que mostra jobs falhos mas não latência nem acesso. Não existe número a medir. O app nunca teve instrumentação exportável, e isso é um achado sobre a instrumentação, não sobre o tamanho do problema.

## Success

- Worked if: na 2ª entrega, depois de `docker compose up` num clone limpo, Daniel abre o dashboard provisionado e responde só por ele: a ação com o maior p95, as 10 ações mais acessadas e as exceções das últimas 24h com classe e backtrace.
- Going wrong: uma exceção lançada num `ImportJob` não aparece no Grafana em até 1 minuto, ou aparece duas vezes.
- Review: na 2ª entrega da pós - Daniel.

## Boundary

In: um Rails::Engine que padroniza a saída de eventos e exceções do Rails em JSON; Loki, Alloy e Grafana como serviços do `compose.yaml`; um dashboard provisionado com desempenho (requisições e jobs), ações mais acessadas e exceções (requisições e jobs).

Out:
- Produção/Kamal: o app nunca foi publicado. O engine fica desligado fora do compose.
- Métricas (Prometheus) e traces (Tempo/OpenTelemetry): os três painéis saem de logs, ver Shape.
- Alertas: um usuário em dev, ninguém de plantão.
- Eventos de domínio (`Rails.event.notify` em models, como import concluído): não foi pedido. A trilha fica pronta para eles.
- Erros de JavaScript no navegador: não foi pedido.
- Linhas de `Rails.logger` em texto livre: continuam só no log de texto.

Unchanged: `config/environments/production.rb` (logger STDOUT), `log/development.log`, Mission Control Jobs, CI, `config/deploy.yml`, `ApplicationJob`.

## Prior art

- Loki indexa só labels, e o conteúdo é JSON parseado na consulta (`| json`): usamos isso. O problema que todo mundo relata é cardinalidade alta de labels (id de usuário ou de request como label explode o índice), e a Key decision 3 existe para evitá-lo.
- Promtail chegou ao fim de vida em 2026-03-02, e o coletor de arquivos oficial agora é o Grafana Alloy (`local.file_match` + `loki.source.file` → `loki.write`): usamos o Alloy.
- Stacks de referência juntam logs, métricas e traces (LGTM). Isso pressupõe tráfego real e plantão, e não compartilhamos nenhuma das duas condições.
- Perspectiva: a imagem all-in-one `grafana/otel-lgtm` sobe tudo num container, mas exige o SDK OpenTelemetry no app. Perde para a convenção `Rails.event`, que já cobre os eventos sem gem nova.

## Shape

O registro é uma linha JSON por evento estruturado do Rails (os nativos `action_controller.request_completed` e `active_job.completed`, mais `error.reported` vindo do `Rails.error`), escrita pelo engine `Telemetry` num arquivo por processo. O Alloy segue esse arquivo e envia para o Loki, e o Grafana consulta o Loki com um datasource e um dashboard provisionados por arquivo. A porta é o formato da linha (Key decision 2): o dashboard inteiro depende dos nomes dos campos, e trocá-los significa reescrever as consultas. O resto é trocável numa tarde.

Alternativa mais pesada: métricas no Prometheus (exporter no app) ao lado dos logs no Loki. Só compensa com tráfego real e janelas longas de percentil ou alerta, e aqui há um usuário em dev.

## Key decisions

1. **A captura é o que o Rails 8.1 já emite. O engine não instrumenta nada novo, só subscreve `Rails.event` e `Rails.error` e serializa.** Requisição e job já saem com controller, action, status, `duration_ms`, `db_runtime` (requisição) e `job_class`, `duration` (job). O engine não envolve `Rails.logger`, não cria API de log própria e não pede que o app mude como loga.
2. **Formato da linha, um objeto JSON por linha: `timestamp` (ISO 8601 UTC, ms), `service` (`web` | `jobs`), `name`, `payload`, `context`, `tags`, `source_location`.** É o contrato entre o engine e o dashboard. Os nomes de `payload` são os do Rails, sem renomear, para que um evento nativo novo apareça sem mexer no engine. O payload já chega filtrado por `filter_parameters`.
3. **Labels no Loki: só `service` e `name`.** `controller`, `action`, `status`, `user_id`, `request_id` e `exception_class` ficam no corpo JSON e são extraídos na consulta. Nenhum id vira label.
4. **Exceção entra na trilha só como `error.reported`, emitido a partir da assinatura do `Rails.error`, com uma ocorrência por exceção.** O payload leva `exception_class`, `message`, `backtrace` (limpo, no máximo 20 linhas), `handled`, `severity` e `source`. Os campos de exceção de `active_job.completed` não são contados como exceção, para evitar a contagem dupla de um job que falha.
5. **Telemetria nunca derruba nem trava o app, e não entra em laço.** Uma falha ao escrever a linha não propaga para a requisição ou o job. A falha do subscriber que o `Rails.event` repassa ao `Rails.error` não pode virar um novo `error.reported` que falha de novo. Não copie o padrão "reportar tudo que falha" para dentro do próprio subscriber.
6. **O engine só escreve quando o processo declara um `service`.** O compose declara `web` e `jobs`. Teste, console e produção não escrevem nada, e os specs verificam eventos pelos test helpers do Rails, nunca pelo arquivo.
7. **"Página" é a ação (`controller#action`), não o path.** O evento nativo não traz o path, e a ação já agrupa `/transactions/12` e `/transactions/13` numa linha só, que é a pergunta "o que é mais acessado". O painel conta todas as ações, inclusive `create` e `update`.

## Work

| Slice | Delivers | Status |
|---|---|---|
| [Telemetry](#telemetry) | Rails::Engine que escreve eventos e exceções em JSON por processo | open — 3 defaults taken |
| [Log pipeline](#log-pipeline) | Loki, Alloy e Grafana no `compose.yaml`, com o datasource provisionado | open — 2 defaults taken |
| [Dashboard](#dashboard) | dashboard "Financial Control" provisionado com três linhas de painéis | open — 1 default taken |

Order: Telemetry → Log pipeline → Dashboard.

Already handled by existing code: job falho visível e reexecutável → Mission Control Jobs; correlação de linhas de texto por requisição → `log_tags [:request_id]`.

Derivable from the repository, left to the plan: estilo Ruby, RSpec e rubocop, como no resto do app; versões de imagem fixadas por tag exata, como `postgres:17` e `playwright@1.63.0` já fazem.

### Telemetry

**Delivers** o engine `Telemetry` (gem local via `path:` no Gemfile, com gemspec próprio) contendo `Telemetry::Engine`, o subscriber de eventos que escreve JSON e o subscriber de erros que emite `error.reported`. **Status: open.** É a porta da Key decision 2.

| State | What should happen |
|---|---|
| Requisição concluída (2xx-5xx) | uma linha `action_controller.request_completed` com `context.request_id`, e `context.user_id` quando há sessão |
| Requisição com exceção não tratada | a linha de `request_completed` (status 500) e uma `error.reported` com `handled: false`, as duas com o mesmo `request_id` |
| Job concluído ou falho | uma linha `active_job.completed`; se falhou, também uma `error.reported` (Key decision 4) |
| Erro tratado (`Rails.error.report(..., handled: true)`) | uma `error.reported` com `handled: true` |
| Arquivo não gravável, disco cheio | requisição e job seguem normalmente, e nenhuma linha é perdida em laço (Key decision 5) |
| Processo sem `service` (teste, console, produção) | nada é escrito (Key decision 6) |
| Payload com campo sensível (`password`, `token`) | valor filtrado como no log de texto |

Alternatives considered: classes soltas em `app/` mais um initializer, que ganha quando não há intenção de reaproveitar nem de mostrar o conceito de Engine. Daniel escolheu o Engine literal.

1. Onde ficam os specs do engine - rodam pela suíte RSpec do app, sem dummy app próprio.
2. Arquivo por processo em `log/telemetry/<service>.jsonl`, sem rotação. Em dev, apagar o arquivo basta.
3. `context.user_id` é posto pelo app (ponto de autenticação), e `context.request_id` pelo próprio engine.

### Log pipeline

**Delivers** os serviços `loki`, `alloy` e `grafana` no `compose.yaml`, com o datasource Loki provisionado e o Grafana em `localhost:3001` (a porta 3000 é do `web`). **Status: open.**

| State | What should happen |
|---|---|
| `docker compose up` num clone limpo | Grafana abre com o datasource Loki pronto, sem configuração manual |
| Alloy parado ou reiniciado | as linhas acumulam no arquivo e são enviadas ao voltar, a partir da última posição (que persiste em volume) |
| Loki fora do ar | o app não percebe. O Alloy retenta |
| Linha que não é JSON válido | é enviada mesmo assim e aparece no painel de logs crus, sem quebrar o pipeline |

1. Acesso ao Grafana - anônimo com papel Viewer, mais o login admin padrão para editar. É só dev.
2. Retenção do Loki - o padrão da imagem, single-binary com armazenamento em filesystem num volume.

### Dashboard

**Delivers** o dashboard "Financial Control", provisionado por arquivo no repositório, com seletor de intervalo de tempo e três linhas de painéis. **Status: open.**

| State | What should happen |
|---|---|
| Desempenho | p50 e p95 de `duration_ms` por `controller#action` ao longo do tempo; tabela das 10 ações com o maior p95 (p95, contagem, `db_runtime` médio); p95 de `duration` por `job_class` |
| Ações mais acessadas | top 10 `controller#action` por contagem no intervalo; requisições por minuto; distribuição de status 2xx/3xx/4xx/5xx |
| Exceções | contagem por `exception_class` ao longo do tempo, com tratada e não tratada separadas; lista das últimas com mensagem, backtrace, `request_id` ou `job_id` e `user_id` |
| Sem dados no intervalo | painéis mostram o vazio padrão do Grafana, sem erro |
| Dashboard editado na UI | a edição não sobrevive a recriar o container. A fonte é o arquivo no repositório |

1. As consultas filtram as ações internas (`Rails::HealthController`, Mission Control) - o filtro fica fora; elas aparecem como qualquer ação.

## Sources

- `.design/controle-de-gastos.md` - restrições do curso, prazo de 2026-10-23, um usuário.
- `.specs/STATE.md` - CI/deploy como próximo passo, convenções AD-001..AD-013.
- [Grafana Alloy: Migrate from Promtail](https://grafana.com/docs/alloy/latest/set-up/migrate/from-promtail/) - fim de vida do Promtail em 2026-03-02, componentes `local.file_match` e `loki.source.file`.
- Código-fonte do Rails 8.1.4 (`ActionController::StructuredEventSubscriber`, `ActiveJob::StructuredEventSubscriber`, `ActionDispatch::Executor`, `ActiveSupport::EventReporter`) - eventos e campos nativos, e exceções de requisição e de job reportadas ao `Rails.error`.
