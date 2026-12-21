# Controle de Gastos

Aplicação web para controle financeiro pessoal. O usuário importa extratos de conta corrente (CSV) e faturas de cartão (PDF). O sistema categoriza as transações por regras de texto e mostra relatórios mensais, histórico por período e gráficos de composição e evolução dos gastos.

**Stack:** Ruby 4.0.10, Rails 8.1.4, SQLite, Hotwire (Turbo + Stimulus), Tailwind CSS (`tailwindcss-rails`), Solid Queue, Solid Cache e Solid Cable, RSpec e Playwright.

## Apresentação

[![Gráfico de gasto por categoria. Clique para assistir ao vídeo de apresentação](docs/tutorial/10-grafico-composicao.png)](docs/demo/apresentacao.webm)

**[Assistir ao vídeo de apresentação](https://github.com/user-attachments/assets/908256d5-3245-4597-9eef-1f62a15b8734)** (cerca de 2 minutos): cadastro, criação da conta com IA a partir do extrato, notificação da importação, categorização com regras, relatório e gráficos.

O mesmo roteiro está no **[tutorial passo a passo com imagens](docs/tutorial.md)**. O vídeo e as imagens são gerados por um teste Playwright (`cd e2e && npm run demo`).

## Sumário

- [Apresentação](#apresentação)
- [Funcionalidades](#funcionalidades)
- [Como rodar](#como-rodar)
- [Testes](#testes)
- [Observabilidade](#observabilidade)
- [Competências avaliadas](#competências-avaliadas)
- [Desenvolvimento com IA](#desenvolvimento-com-ia)
- [Decisões e documentação](#decisões-e-documentação)

## Funcionalidades

- **Cadastro e login** com conta própria e senha forte. Cada usuário vê só os próprios dados.
- **Contas** (conta corrente, cartão), cada uma ligada a um formato de importação.
- **Formatos de importação:** o usuário salva o padrão de leitura dos extratos e das faturas do seu banco ([detalhes abaixo](#formatos-de-importação-padrões-de-extratos-e-faturas)).
- **Nova conta com IA:** para um banco que ainda não tem formato, um modelo de linguagem lê o arquivo enviado e propõe o padrão de leitura. O sistema cria o formato e a conta e importa as transações ([detalhes abaixo](#formato-gerado-por-ia)).
- **Importação** de extratos CSV e faturas PDF em segundo plano, com status atualizado na tela, deduplicação e conferência do total da fatura. Uma importação parada há mais de 30 minutos (por exemplo, porque o worker caiu) passa a `failed` sozinha e pode ser apagada ou reenviada.
- **Categorias e subcategorias** (um nível), separadas em despesa, transferência e receita.
- **Regras de categorização:** um trecho de texto da descrição leva a uma categoria. A regra vale nas próximas importações e pode ser aplicada às transações já importadas.
- **Transações** com filtros por mês, período, conta, categoria e descrição (sem diferenciar acentos), e categorização pela própria lista.
- **Relatórios:** mensal por categoria, histórico de vários meses em tabela e gráficos de composição e evolução.

### Formatos de importação (padrões de extratos e faturas)

Cada banco escreve extratos e faturas de um jeito. Em vez de uma classe Ruby por banco, o usuário cadastra pela tela **Formatos de importação** (`/import_formats`) como o sistema deve ler o arquivo. Cada conta aponta para um formato, que não muda depois que a conta é criada (`attr_readonly`). Um banco novo entra por cadastro, sem código nem deploy ([AD-012](.specs/STATE.md), [`.design/formatos-de-importacao.md`](.design/formatos-de-importacao.md)).

**Campos de um formato CSV**

| Campo | Para que serve |
|---|---|
| Cabeçalho do CSV | linha de cabeçalho exatamente como no arquivo. Um arquivo com outro cabeçalho é recusado |
| Coluna da data, do valor e da descrição | nomes das colunas que viram a transação |
| Coluna do identificador | opcional. Identificador único usado para não importar a mesma transação duas vezes |
| Formato da data | no estilo `strftime`, por exemplo `%d/%m/%Y` |

**Campos de um formato PDF** (regex aplicadas ao texto extraído por `pdftotext -layout`)

| Campo | Para que serve |
|---|---|
| Texto de identificação | texto que precisa aparecer no arquivo, como o nome do banco |
| Padrão de vencimento | regex com os grupos nomeados `day`, `month` e `year`. Obrigatório quando a linha não tem ano |
| Padrão de seção | regex que marca onde começam as transações |
| Padrão de candidatas | regex que seleciona as linhas que podem ser transação |
| Padrão da linha | regex com os grupos `description`, `amount` e `date` (ou `day` + `month`). O grupo `credit`, opcional, marca estornos |
| Padrão do total impresso | regex que captura o total da fatura, para conferir com a soma das linhas lidas |
| Prefixo excluído do total | linhas que começam com este texto (por exemplo `IOF`) ficam fora da conferência |

Os dois tipos têm também **Formato do valor** (ponto ou vírgula decimal) e **Sinal** (manter ou inverter, para faturas em que a despesa vem positiva).

**Formatos padrão.** No cadastro do usuário, [`DefaultImportFormats`](app/services/default_import_formats.rb) cria três formatos prontos, que servem de exemplo para os próximos:

| Formato | Tipo | Destaque |
|---|---|---|
| Conta Nubank | CSV | usa o `Identificador` do banco para deduplicar |
| Cartão Nubank | PDF | data sem ano (vem do vencimento), estorno marcado por `−`, IOF fora do total |
| Cartão XP | PDF | identificado pelo texto "Cartão XP", vencimento na linha abaixo do rótulo |

**Prévia antes de importar.** Na edição do formato, o usuário envia um arquivo de amostra e vê as linhas lidas, o vencimento, o total impresso, o total lido e a divergência entre eles, sem gravar nada ([`ImportFormats::Preview`](app/services/import_formats/preview.rb)). Se uma linha não casa com o padrão, a mensagem mostra o número e o texto dela.

**Proteções**

- As regex são validadas ao salvar: precisam compilar e ter os grupos nomeados exigidos ([`ImportFormat`](app/models/import_format.rb)).
- Toda regex tem limite de 2 segundos por execução ([`Regexp.timeout`](config/initializers/regexp_timeout.rb)), então um padrão mal escrito não trava o worker.
- Um formato usado por alguma conta não pode ser apagado ("Formato usado por N contas", em [`ImportFormatsController#destroy`](app/controllers/import_formats_controller.rb)).
- O usuário não cadastra código, só dados interpretados por um vocabulário fechado. Executar código do usuário no servidor ficou fora do escopo de propósito, assim como OFX e PDF escaneado.

A leitura em si é feita por [`Importers::Csv`](app/services/importers/csv.rb) e [`Importers::Pdf`](app/services/importers/pdf.rb), escolhidos pelo tipo de arquivo do formato.

#### Formato gerado por IA

Escrever as regex de um banco novo é um ciclo de tentativa e erro. Por isso a tela de importação oferece a opção **Nova conta com IA**: o usuário envia o arquivo e informa só o nome da conta. O `Import` nasce sem conta ([AD-016](.specs/STATE.md)), e o job chama [`ImportFormats::Generation`](app/services/import_formats/generation.rb), que pede a um modelo de linguagem, via [RubyLLM](https://rubyllm.com), os campos de um `ImportFormat` ([design](.design/formato-com-ia.md), [spec](.specs/features/import_format_ai/spec.md)).

- **A IA preenche dados, não escreve código.** A resposta usa saída estruturada (`with_schema`) com os campos de `ImportFormat`, e `amount_format` e `sign` são restritos aos valores das enums. O formato proposto passa pelas mesmas validações de um formato digitado e roda com o mesmo limite de tempo de regex.
- **O que vai ao modelo:** o texto do arquivo (no PDF, a saída de `PdfText`; no CSV, o conteúdo cru), cortado em 30 KB, junto com a descrição de cada campo, as regras de leitura e os formatos padrão como exemplo.
- **Só é aceito o formato que lê o arquivo:** todas as linhas precisam ser lidas, o arquivo precisa ter ao menos uma transação e, no PDF, o total impresso precisa ser capturado e conferir com a soma das linhas.
- **Até três tentativas:** quando a proposta falha (fora do schema, validação, leitura ou total), o erro volta ao modelo na chamada seguinte. Erros do provedor (sem chave, 401, contexto excedido) encerram na hora, sem gastar tentativa. Depois da terceira falha, o `Import` termina `failed` com a última mensagem.
- **Tudo ou nada:** no sucesso, o formato, a conta e as transações são gravados numa única transação de banco. Uma falha não deixa formato nem conta órfãos. O formato criado aparece em **Formatos de importação** e pode ser editado como qualquer outro; as próximas importações dessa conta não usam IA.
- **Observável:** cada tentativa emite o evento `import_format_generation.attempt` com modelo, resultado, erro e tokens usados ([Observabilidade](#observabilidade)).

**Configuração.** O modelo vem só da configuração da app ([`config/initializers/ruby_llm.rb`](config/initializers/ruby_llm.rb)). Sem `IMPORT_FORMAT_AI_MODEL`, a opção não aparece e um `POST` com ela é recusado.

| Variável | Para que serve |
|---|---|
| `IMPORT_FORMAT_AI_MODEL` | nome do modelo, como o RubyLLM o conhece |
| `IMPORT_FORMAT_AI_PROVIDER` | opcional. Força o provedor, para modelos que o RubyLLM não conhece (por exemplo `ollama`) |
| `OPENAI_API_KEY`, `ANTHROPIC_API_KEY`, `GEMINI_API_KEY`, `DEEPSEEK_API_KEY`, `OPENROUTER_API_KEY`, `MISTRAL_API_KEY` | chave do provedor |
| `OLLAMA_API_BASE` | endereço de um modelo local (padrão `http://localhost:11434/v1`) |

**Privacidade:** o texto do arquivo vai ao provedor sem mascaramento. Para não mandar nada para fora, use um modelo local com Ollama.

## Como rodar

O desenvolvimento roda todo em Docker Compose ([AD-009](.specs/STATE.md)). O host não precisa de Ruby, `libpq-dev` nem `poppler-utils`.

| Item | Valor |
|---|---|
| Versão do Ruby | 4.0.10 ([`.ruby-version`](.ruby-version)) |
| Dependências de sistema | SQLite, `poppler-utils` (`pdftotext`), Node + Chromium só para os testes E2E. Tudo vem no [`Dockerfile.dev`](Dockerfile.dev) |
| Banco de dados | SQLite em `storage/*.sqlite3` (um arquivo por banco: principal, queue, cable e cache) |
| Fila de jobs | Solid Queue, no serviço `jobs` (`bin/jobs`), que também roda as tarefas recorrentes de [`config/recurring.yml`](config/recurring.yml) (`fail_stale_imports`, a cada 5 minutos) |
| Monitoramento (só em desenvolvimento) | serviços `loki`, `alloy` e `grafana` |
| E-mails (só em desenvolvimento) | serviço `mailcatcher`: o app envia por SMTP e os e-mails aparecem em http://localhost:1080, sem sair da máquina |

```bash
docker compose build
docker compose run --rm web bin/rails db:prepare   # cria e migra o banco
docker compose run --rm web bin/rails db:seed      # opcional: usuário demo@example.com / senha-segura-123
docker compose up                                  # web em http://localhost:3000, Grafana em http://localhost:3001, MailCatcher em http://localhost:1080
```

Se a porta 3001 estiver ocupada: `GRAFANA_PORT=3030 docker compose up`. Para a 1080: `MAILCATCHER_PORT=1081 docker compose up`.

Para habilitar a opção **Nova conta com IA**, defina `IMPORT_FORMAT_AI_MODEL` e a chave do provedor no `.env` da raiz ou no ambiente antes do `docker compose up` ([variáveis](#formato-gerado-por-ia)).

Os comandos Rails, RSpec, RuboCop e Brakeman rodam no container:

```bash
docker compose run --rm web bin/rails console
docker compose run --rm web bin/rubocop
docker compose run --rm web bin/brakeman --no-pager
```

**Deploy (Kamal):** [`config/deploy.yml`](config/deploy.yml) é público e não guarda IP, domínio nem chaves. Esses valores vêm de variáveis de ambiente e de `.kamal/secrets` (fora do git):

```bash
cp .envrc.example .envrc                 # KAMAL_SERVER_IP, KAMAL_APP_HOST, KAMAL_SSH_KEY (direnv ou export)
cp .kamal/secrets.example .kamal/secrets # RAILS_MASTER_KEY, RESEND_API_KEY, OPENROUTER_API_KEY
docker compose run --rm kamal config     # confere o YAML renderizado
docker compose run --rm kamal setup      # primeiro deploy
docker compose run --rm kamal deploy     # deploys seguintes
docker compose run --rm kamal logs       # acompanha os logs
```

O Kamal roda pelo serviço `kamal` do `compose.yaml`, então só é preciso ter o Docker (o `bin/kamal` da gem continua funcionando). A chave SSH não pode ter senha. O Kamal constrói a imagem a partir do último commit; mudanças não commitadas ficam de fora.

A imagem não passa pelo Docker Hub: o Kamal sobe um registry local (`localhost:5555`, precisa do Docker rodando na sua máquina) e a VPS puxa a imagem por um túnel SSH.

O app divide a VPS com outros apps Kamal: o `kamal-proxy` é compartilhado e roteia pelo domínio (`KAMAL_APP_HOST`, com registro DNS A apontando para a VPS). Os bancos SQLite ficam no volume `financial_control_storage`.

## Testes

Tudo roda no container `web`.

```bash
docker compose run --rm web bundle exec rspec                      # unidade e request
docker compose run --rm -e RAILS_ENV=test -e E2E=1 web bin/rails db:prepare   # uma vez: banco storage/test_e2e.sqlite3
docker compose run --rm web bin/e2e                                # navegador (instala dependências e sobe o servidor sozinho)
docker compose run --rm web bin/e2e imports                        # um arquivo
```

Os testes de navegador ficam em `e2e/playwright/e2e`. Use `bin/e2e` (ou `cd e2e && npx playwright test`): rodar `npx playwright test` na raiz ou um `playwright` global dá "No tests found". Dados de teste vêm de `e2e/app_commands` (cypress-on-rails): `appFactories` chama as factories de `spec/factories`, e `appScenario` roda um arquivo de `e2e/app_commands/scenarios`. Falhas deixam screenshot e trace em `e2e/test-results` (`npx playwright show-trace <arquivo>`).

A estratégia de testes está explicada em [Testes automatizados](#3-testes-automatizados).

## Observabilidade

A aplicação registra requisições, jobs e exceções e mostra tudo num dashboard do Grafana. O monitoramento existe só em desenvolvimento ([AD-014](.specs/STATE.md)).

### Visão geral

```
Rails.event / Rails.error          (eventos nativos do Rails 8.1 e da aplicação)
        │
        ▼
engine Telemetry                   (engines/telemetry: serializa cada evento em JSON)
        │  append
        ▼
log/telemetry/<service>.jsonl      (web.jsonl, jobs.jsonl)
        │  leitura do arquivo
        ▼
Grafana Alloy  ──push──▶  Loki  ◀──LogQL──  Grafana (dashboard "Financial Control")
```

A aplicação nunca fala com o Loki. Ela só acrescenta linhas a um arquivo local, e o Alloy lê esse arquivo e envia ao Loki. Por isso uma requisição nunca espera pelo Loki, e o Loki fora do ar não derruba a aplicação. Quando o Loki volta, o Alloy continua de onde parou.

### Como acessar

```bash
docker compose up        # sobe web, jobs, db, mailcatcher, loki, alloy e grafana
```

- Grafana em http://localhost:3001 (mude a porta com `GRAFANA_PORT=3030 docker compose up`).
- O acesso anônimo entra como Viewer, e o admin é `admin` / `admin`.
- O dashboard **Financial Control** e o datasource Loki já vêm configurados.
- Para consultas livres, use **Explore** com o datasource Loki.

A telemetria é ligada pela variável `TELEMETRY_SERVICE`, que dá nome ao arquivo e à label `service`. O [`compose.yaml`](compose.yaml) usa `web` no serviço web e `jobs` no serviço de jobs. Sem a variável, ou com um valor fora de `/\A[a-z][a-z0-9_]*\z/`, a telemetria fica desligada; no segundo caso, um aviso vai para o log. No ambiente de teste ela não liga sozinha: os specs que precisam dela chamam `Telemetry.start` e `Telemetry.stop`.

### O que é gravado

Cada evento vira uma linha JSON em `log/telemetry/<service>.jsonl`:

```json
{
  "timestamp": "2026-11-23T00:46:52.599Z",
  "service": "web",
  "name": "action_controller.request_completed",
  "payload": { "controller": "ReportsController", "action": "index", "status": 200, "duration_ms": 118.33, "db_runtime": 20.9, "queries_count": 25 },
  "context": { "request_id": "b827e5ca-3319-4d5d-b2ab-33127a891a06", "user_id": 1 },
  "tags": {},
  "source_location": { "filepath": ".../structured_event_subscriber.rb", "lineno": 33, "label": "ActionController::StructuredEventSubscriber#process_action" }
}
```

| Evento (`name`) | Origem | Para que serve |
|---|---|---|
| `action_controller.request_completed` | Rails 8.1 | latência, volume e status HTTP por `controller#action` |
| `active_job.completed` | Rails 8.1 | duração por classe de job |
| `error.reported` | [`ErrorSubscriber`](engines/telemetry/lib/telemetry/error_subscriber.rb), a partir de `Rails.error` | classe, mensagem, backtrace, `handled`, `severity`, `source` e, em jobs, `job_class` e `job_id` |
| `import_format_generation.attempt` | [`ImportFormats::Generation`](app/services/import_formats/generation.rb) | cada tentativa de gerar um formato com IA: modelo, resultado, erro e tokens usados |

O `context` de cada evento é preenchido sem a aplicação precisar repassá-lo:

- `request_id` vem do middleware [`RequestContext`](engines/telemetry/lib/telemetry/request_context.rb), que roda logo depois de `ActionDispatch::RequestId`.
- `user_id` é definido por [`Current`](app/models/current.rb) quando a sessão é carregada.

Os eventos só de debug do Rails (SQL, renderização de templates) ficam de fora porque o engine desliga `Rails.event.debug_mode`. Eles encheriam o arquivo, e nenhum painel usa esses dados.

### Componentes do engine

O engine é uma gem local ([`telemetry.gemspec`](engines/telemetry/telemetry.gemspec)) que depende só de `Rails.event` e `Rails.error`. Ele não conhece nenhum model da aplicação.

| Arquivo | Papel |
|---|---|
| [`telemetry.rb`](engines/telemetry/lib/telemetry.rb) | `boot` lê `TELEMETRY_SERVICE`; `start` valida o nome, desliga o modo debug e registra os dois subscribers; `stop` desfaz tudo |
| [`engine.rb`](engines/telemetry/lib/telemetry/engine.rb) | insere o middleware e chama `Telemetry.boot` em `after_initialize` |
| [`event_subscriber.rb`](engines/telemetry/lib/telemetry/event_subscriber.rb) | assina `Rails.event` e escreve cada evento como uma linha JSON |
| [`error_subscriber.rb`](engines/telemetry/lib/telemetry/error_subscriber.rb) | assina `Rails.error` e reemite cada exceção como o evento `error.reported` |
| [`request_context.rb`](engines/telemetry/lib/telemetry/request_context.rb) | middleware que põe o `request_id` no contexto |

Garantias do engine:

- **Dados sensíveis filtrados:** o `context` passa pelo mesmo `filter_parameters` dos logs do Rails ([`filter_parameter_logging.rb`](config/initializers/filter_parameter_logging.rb)). Por isso os tokens da IA são gravados sob `usage`: uma chave com "token" no nome seria mascarada.
- **Escrita segura entre threads:** um `Mutex` protege a escrita, e o arquivo é aberto em modo append. Assim linhas do Puma e do Solid Queue não se misturam.
- **Sem loop de erros:** o Rails reporta um subscriber que falha ao `Rails.error`, e a telemetria transformaria esse erro num novo evento. Por isso uma falha de escrita é capturada em `EventSubscriber#emit` e vai só para o `Rails.logger`.
- **Backtrace enxuto:** o backtrace passa pelo `Rails.backtrace_cleaner` e fica com no máximo 20 linhas.

### Pipeline Alloy → Loki

O [`config.alloy`](config/telemetry/config.alloy) faz o seguinte:

1. Lê `log/telemetry/*.jsonl` (a pasta `log/` é montada só para leitura no container do Alloy).
2. Cria a label `service` a partir do nome do arquivo.
3. Cria a label `name` a partir do campo `name` do JSON. Uma linha que não é JSON fica com `name="unparsed"`, para continuar visível.
4. Usa o campo `timestamp` como horário do log, em vez da hora em que o Alloy leu a linha.
5. Remove a label `filename` e envia ao Loki. Se o Loki estiver fora do ar, retenta sem limite (`max_backoff_retries = 0`), em vez de descartar o lote depois de cerca de 6 minutos.

As únicas labels são `service` e `name`. No Loki, labels formam o índice, e cada combinação delas vira uma stream separada. Colocar `user_id` ou `request_id` como label criaria milhares de streams. Esses campos ficam dentro da linha e são lidos na consulta com `| json`. O [`loki.yaml`](config/telemetry/loki.yaml) define `discover_service_name: []` para que o Loki não crie a label `service_name` por conta própria.

### Dashboard "Financial Control"

O dashboard é definido em [`financial-control.json`](config/telemetry/grafana/dashboards/financial-control.json) e carregado pelo Grafana na subida.

| Linha | Painéis |
|---|---|
| Desempenho | latência p50/p95 por `controller#action`, as 10 ações mais lentas (p95), duração p95 por classe de job |
| Mais acessadas | as 10 ações mais acessadas, requisições por minuto, contagem por status HTTP (2xx, 3xx, 4xx, 5xx) |
| Exceções | exceções por classe e por `handled`, últimas exceções com `request_id`, `job_id`, `user_id` e backtrace |

Exemplos de consulta para o Explore:

```logql
# Requisições lentas (> 500 ms)
{service="web", name="action_controller.request_completed"} | json | payload_duration_ms > 500

# Todos os eventos de uma requisição
{service="web"} | json | context_request_id="b827e5ca-3319-4d5d-b2ab-33127a891a06"

# Tentativas de geração de formato com IA que falharam
{name="import_format_generation.attempt"} | json | payload_result != "accepted"
```

O `| json` achata o JSON com `_`: `payload.duration_ms` vira `payload_duration_ms`, e `context.request_id` vira `context_request_id`.

### Como estender

- **Novo evento:** chame `Rails.event.notify("dominio.acao", campo: valor)` em qualquer ponto da aplicação. O evento sai no arquivo e no Loki sem nenhuma mudança no engine.
- **Novo painel:** edite `financial-control.json`, ou crie o painel na interface e exporte o JSON para esse arquivo. O dashboard é provisionado com `allowUiUpdates: false`, então mudanças feitas só na interface não são salvas.
- **Mudança de configuração:** as configs de Loki, Alloy, Grafana e o `compose.yaml` têm uma cópia revisada em [`spec/fixtures/files/telemetry/`](spec/fixtures/files/telemetry). Os specs de [`spec/telemetry`](spec/telemetry) falham até essa cópia ser atualizada junto, para que nenhuma mudança de config passe sem revisão.
- **Contrato:** o formato da linha é o contrato com o dashboard. Renomear um campo de payload, como `duration_ms`, exige reescrever as consultas que o usam.

### Limitações

Só desenvolvimento: não há telemetria em produção, métricas (Prometheus), traces nem alertas. O Loki roda como um único processo, guarda os dados em disco local, no volume `loki_data`, e não tem autenticação.

## Competências avaliadas

| # | Competência | Onde está | Situação |
|---|---|---|---|
| 1 | Ruby | `app/services/importers/`, `app/services/report_*.rb` | ✅ |
| 2 | Arquitetura Rails | `app/`, `config/routes.rb` | ✅ |
| 3 | Testes automatizados | `spec/`, `e2e/`, `.simplecov` | ✅ |
| 4 | APIs e microsserviços | — | Não se aplica |
| 5 | Segurança | `app/controllers/concerns/authentication.rb`, `config/initializers/` | ✅ (HTTPS pendente) |
| 6 | Performance | controllers, `app/services/imports/process.rb`, `db/schema.rb` | ✅ |
| 7 | Escalabilidade | `app/jobs/`, `config/queue.yml` | ✅ |
| 8 | Design patterns | `app/services/`, `engines/telemetry/` | ✅ |
| 9 | Error-Driven Development | `app/services/imports/process.rb`, `engines/telemetry/`, `.specs/LESSONS.md` | ✅ |
| 10 | DevOps | `compose.yaml`, `.github/workflows/ci.yml` | ✅ |
| 11 | Gerenciamento de projeto | `.design/`, `.specs/` | ✅ |
| 12 | Arquitetura de software | todo o projeto | ✅ |

### 1. Ruby

- **Orientação a objetos e injeção de dependência:** os services recebem colaboradores pelo construtor, com valor padrão. Exemplos: [`Imports::Process`](app/services/imports/process.rb) (`importer:`, `matcher:`), [`Importers::Pdf`](app/services/importers/pdf.rb) (`pdf_text:`) e [`UserRegistration`](app/services/user_registration.rb) (`defaults:`, `import_formats:`). Nos testes, cada dependência é trocada por um dublê sem monkey patch.
- **Módulos:** [`Importers`](app/services/importers.rb) serve de namespace e de fábrica. [`Importers::Format`](app/services/importers/format.rb) e [`Importers::FailureMessage`](app/services/importers/failure_message.rb) são módulos de funções puras, sem estado.
- **Mixins:** o concern [`Authentication`](app/controllers/concerns/authentication.rb) (`ActiveSupport::Concern`, com `included` e `class_methods`) entra no `ApplicationController`. [`ComponentsHelper`](app/helpers/components_helper.rb) entra nas views.
- **Blocos e lambdas:** `normalizes :name, with: ->(name) { name.strip }` nos models, scopes com lambda em [`Transaction`](app/models/transaction.rb), `rate_limit ... with: -> { ... }` em [`SessionsController`](app/controllers/sessions_controller.rb#L3) e `Enumerator.produce(from, &:next_month)` em [`ReportFilter#months`](app/services/report_filter.rb#L15).
- **Enumerable:** os relatórios montam a hierarquia de categorias em memória com `partition`, `group_by`, `flat_map`, `each_with_index.sort_by` (ordenação estável no empate), `filter_map` e `sum`. Veja [`MonthlyReport`](app/services/monthly_report.rb), [`ReportHistory`](app/services/report_history.rb) e [`ReportChart`](app/services/report_chart.rb).
- **Tratamento de exceções:** há uma hierarquia própria em [`app/services/importers.rb`](app/services/importers.rb): `Importers::Error`, `UnrecognizedFile`, e `UnreadableLine`, que carrega `line_number` e `text`. `Import::InvalidTransition` protege a máquina de estados de [`Import`](app/models/import.rb). Os `rescue` são específicos (`CSV::MalformedCSVError`, `Date::Error`, `RegexpError`).
- **Boas práticas da linguagem:** objetos de valor imutáveis com `Data.define` ([`Importers::Row`](app/services/importers/row.rb), [`Importers::Result`](app/services/importers/result.rb), `MonthlyReport::Row`), métodos de uma linha (endless methods), constantes congeladas, `||=` para memoização e estilo verificado pelo RuboCop ([`rubocop-rails-omakase`](.rubocop.yml)).

### 2. Arquitetura Rails

- **MVC e REST:** as rotas são só `resources` com as ações CRUD necessárias ([`config/routes.rb`](config/routes.rb)). Quando aparece uma ação nova, ela vira recurso próprio em vez de ação customizada: a raiz é [`LatestReportsController#show`](app/controllers/latest_reports_controller.rb), que redireciona ao último mês com dados.
- **Active Record:** validações, `enum`, scopes, `normalizes`, `attr_readonly` (o formato de importação de uma conta não muda depois de criada, em [`Account`](app/models/account.rb)) e validações customizadas (hierarquia de 1 nível em [`Category`](app/models/category.rb), regex que compila e tem os grupos nomeados exigidos em [`ImportFormat`](app/models/import_format.rb)).
- **Action Controller:** os controllers só orquestram. Buscam a partir de `Current.user`, filtram parâmetros com `params.expect`, delegam a um service e respondem HTML ou Turbo Stream ([`TransactionsController#update`](app/controllers/transactions_controller.rb)).
- **Service Objects:** a regra de negócio fica em [`app/services`](app/services), como importação, categorização, relatórios e cadastro.
- **Jobs finos:** [`ImportJob`](app/jobs/import_job.rb), [`ApplyCategoryToMatchingJob`](app/jobs/apply_category_to_matching_job.rb) e [`FailStaleImportsJob`](app/jobs/fail_stale_imports_job.rb) têm uma linha cada e só chamam o service.
- **Hotwire:** o status da importação é atualizado em tempo real por `Turbo::StreamsChannel.broadcast_replace_to` ([`Imports::Process#broadcast`](app/services/imports/process.rb#L69)). A categorização inline usa [`update.turbo_stream.erb`](app/views/transactions/update.turbo_stream.erb).
- **Organização:** componentes visuais são helpers `*_tag` com partials em [`app/views/components`](app/views/components) ([AD-010](.specs/STATE.md)). O monitoramento é um Rails::Engine separado em [`engines/telemetry`](engines/telemetry).

### 3. Testes automatizados

A suíte segue uma pirâmide, e cada camada testa o que é mais barato verificar nela:

| Camada | Onde | O que cobre |
|---|---|---|
| Unidade (models) | [`spec/models`](spec/models) | validações, scopes, máquina de estados de `Import` |
| Unidade (services) | [`spec/services`](spec/services) | regras de negócio: parsers com arquivos reais anonimizados ([`spec/fixtures/files`](spec/fixtures/files)), relatórios, categorização |
| Jobs e helpers | [`spec/jobs`](spec/jobs), [`spec/helpers`](spec/helpers) | delegação e descarte de jobs, componentes de view |
| Request | [`spec/requests`](spec/requests) | status HTTP exato, redirecionamentos, isolamento entre usuários (404 para registro alheio) |
| End-to-end | [`e2e/playwright/e2e`](e2e/playwright/e2e) | todas as telas e a jornada principal no Chromium, incluindo Stimulus e Turbo |
| Configuração | [`spec/telemetry`](spec/telemetry) | as configs de Loki, Alloy e Grafana são fixadas numa cópia revisada |

**Por que essa estratégia:**

- A lógica fica em services, então quase tudo é testado sem HTTP nem navegador, o que é rápido e preciso.
- Os request specs garantem o contrato HTTP e a segurança. A lição [L-008](.specs/LESSONS.md) exige criar outros usuários antes e depois do usuário da sessão, para que um bug de dono errado não passe.
- Os testes E2E usam `@playwright/test` (Node), com dados criados por `cypress-on-rails` a partir das mesmas factories do RSpec ([AD-015](.specs/STATE.md)). Eles cobrem o JavaScript, que os testes Ruby não alcançam.
- A cobertura é medida com SimpleCov, com mínimo de 98% de linhas e 93% de branches exigido no CI ([`.simplecov`](.simplecov)).
- Cada feature passou por um verificador independente com testes de mutação. Os relatórios estão em `.specs/features/*/validation.md`, por exemplo [telemetria](.specs/features/telemetry/validation.md).

### 5. Segurança

- **Autenticação:** gerador nativo do Rails com `has_secure_password` (bcrypt) ([`User`](app/models/user.rb)). A sessão fica em cookie assinado com `httponly: true` e `same_site: :lax` ([`authentication.rb`](app/controllers/concerns/authentication.rb#L44)), e cada sessão é um registro em `sessions`, que pode ser revogado.
- **Senha forte:** no mínimo 8 caracteres (até 72 bytes, limite do bcrypt), com pelo menos uma letra e um caractere especial. A senha não pode estar na lista de senhas comuns ([`config/common_passwords.txt`](config/common_passwords.txt), derivada do SecLists mais variações em português) nem conter a parte do e-mail antes do `@` ([`User`](app/models/user.rb)). A regra vale no cadastro e na redefinição de senha. Senhas antigas só passam por ela quando são trocadas.
- **Proteção contra força bruta:** `rate_limit to: 10, within: 3.minutes` no login ([`SessionsController`](app/controllers/sessions_controller.rb#L3)).
- **Autorização por posse:** todo acesso parte de `Current.user` (`Current.user.transactions.find(...)`), então registro de outro usuário responde 404 ([AD-005](.specs/STATE.md)). Não existe consulta global por `id`.
- **Validação de entrada:** strong parameters com `params.expect`. Upload restrito a `.csv`/`.pdf` de até 5 MB ([`Import`](app/models/import.rb)). Parâmetros de data e mês passam por regex antes do `Date.strptime` ([`Transaction.month_from_param`](app/models/transaction.rb)).
- **SQL Injection:** só placeholders `?` e `sanitize_sql_like` nas buscas com `ILIKE` ([`Transaction.description_matching`](app/models/transaction.rb#L15), [`Categories::ApplyToMatching`](app/services/categories/apply_to_matching.rb)).
- **XSS:** o ERB escapa a saída por padrão, e os helpers compõem HTML com `safe_join` e `link_to` em vez de `html_safe` ([`ComponentsHelper`](app/helpers/components_helper.rb)).
- **CSRF:** token padrão do `ActionController::Base` em todo formulário, e `button_to` para ações destrutivas.
- **ReDoS:** os padrões de `ImportFormat` são regex escritas pelo usuário. Por isso elas são validadas na gravação ([`ImportFormat#patterns_compile`](app/models/import_format.rb#L46)) e toda execução tem limite de tempo global ([`Regexp.timeout = 2`](config/initializers/regexp_timeout.rb)).
- **Dados sensíveis:** [`filter_parameter_logging`](config/initializers/filter_parameter_logging.rb) filtra senha, e-mail e tokens dos logs, e o mesmo filtro é aplicado ao contexto da telemetria ([`EventSubscriber`](engines/telemetry/lib/telemetry/event_subscriber.rb)).
- **Análise automática no CI:** Brakeman, bundler-audit e `importmap audit` ([`ci.yml`](.github/workflows/ci.yml)), e Dependabot para gems e actions ([`dependabot.yml`](.github/dependabot.yml)).
- **HTTPS:** `assume_ssl` e `force_ssl` ligados em [`production.rb`](config/environments/production.rb), com o certificado emitido pelo `kamal-proxy` (Let's Encrypt), e `config.hosts` restrito a `APP_HOST`.
- **Pendente:** a Content Security Policy segue comentada em [`content_security_policy.rb`](config/initializers/content_security_policy.rb).

### 6. Performance

| Otimização | Onde | Ganho |
|---|---|---|
| Eager loading (`includes`) | [`TransactionsController`](app/controllers/transactions_controller.rb#L10), [`ImportsController`](app/controllers/imports_controller.rb#L5), `AccountsController`, `CategoriesController`, `CategoryRulesController` | evita N+1: a lista de transações faz uma query por tabela em vez de duas por linha (conta e categoria) |
| Inserção em lote | [`Imports::Process#persist`](app/services/imports/process.rb#L35) (`insert_all ... unique_by`) | uma fatura com centenas de linhas vira um `INSERT` só, e a deduplicação por `external_id` fica no índice único, sem `SELECT` por linha |
| Atualização em lote | [`Categories::ApplyToMatching`](app/services/categories/apply_to_matching.rb), [`CategoryRemoval`](app/services/category_removal.rb) (`update_all`) | um `UPDATE` em vez de carregar e salvar cada registro |
| Agregação no banco | [`ReportHistory#spent`](app/services/report_history.rb), [`MonthlyReport`](app/services/monthly_report.rb) (`group(:category_id, :reference_month).sum`) | o relatório de 12 meses é uma query agregada, sem carregar transações em memória |
| Regras carregadas uma vez | [`CategoryMatcher.for`](app/services/category_matcher.rb) | a importação lê as regras do usuário uma vez e categoriza cada linha em memória |
| Memoização | `@rows ||=`, `@spent ||=`, regex compiladas em [`Importers::Pdf`](app/services/importers/pdf.rb) | cada regex é compilada uma vez por importação, não uma vez por linha |
| Paginação | Kaminari nas listagens | o tamanho da resposta não cresce com o histórico |
| Índices | [`db/schema.rb`](db/schema.rb) | únicos com `lower(name)` por usuário (unicidade sem diferenciar maiúsculas), índice parcial `index_imports_one_completed_statement`, `reference_month` (filtro dos relatórios) e todas as chaves estrangeiras |

### 7. Escalabilidade

- **Processamento assíncrono:** extrair texto de PDF e aplicar regra a transações antigas pode demorar. Por isso essas tarefas rodam em background com Solid Queue ([`ImportJob`](app/jobs/import_job.rb), [`ApplyCategoryToMatchingJob`](app/jobs/apply_category_to_matching_job.rb)). A requisição responde na hora e a tela recebe o resultado via Turbo Stream. Tarefas periódicas, como destravar importações paradas, são tarefas recorrentes do próprio Solid Queue ([`config/recurring.yml`](config/recurring.yml)), sem cron externo.
- **Filas em processo separado:** o serviço `jobs` do [`compose.yaml`](compose.yaml) roda `bin/jobs` e escala independente do `web`. Em produção, a fila usa banco próprio (`solid_queue.connects_to` em [`production.rb`](config/environments/production.rb), [`config/queue.yml`](config/queue.yml)).
- **Cache e WebSocket sem Redis:** Solid Cache ([`config/cache.yml`](config/cache.yml)), Solid Queue e Solid Cable ficam em arquivos SQLite. É uma infraestrutura a menos para operar.
- **Particionamento por usuário:** todo dado pertence a um usuário, e os índices começam por `user_id` ou `account_id`, então as consultas não varrem dados de outros usuários.
- **Crescimento sem código:** um banco novo entra por cadastro de `ImportFormat`, sem código nem deploy ([AD-012](.specs/STATE.md), [formatos de importação](#formatos-de-importação-padrões-de-extratos-e-faturas)).
- **Arquitetura desacoplada:** a telemetria escreve um arquivo JSONL que o Alloy lê, então a aplicação nunca espera o Loki ([AD-014](.specs/STATE.md)).

### 8. Design patterns

| Padrão | Onde | Por que |
|---|---|---|
| Service Object | [`app/services`](app/services) | tira a regra de negócio de models e controllers e permite testá-la isolada |
| Strategy | [`Importers::Csv`](app/services/importers/csv.rb) e [`Importers::Pdf`](app/services/importers/pdf.rb) | os dois têm a mesma interface `call(path) → Importers::Result`, e `Imports::Process` não sabe qual está usando |
| Factory | [`Importers.for(import_format)`](app/services/importers.rb#L15) | escolhe a estratégia pelo `file_type` do formato salvo pelo usuário, num único ponto |
| Value Object | `Data.define` em [`Importers::Row`](app/services/importers/row.rb), [`Importers::Result`](app/services/importers/result.rb), `ImportFormats::Preview::Result` | dados imutáveis entre o parser e a persistência, com igualdade por valor |
| State (máquina de estados) | [`Import#start`, `#complete`, `#mark_failed`](app/models/import.rb#L23) | transições só a partir do estado válido; fora dele, `InvalidTransition` |
| Observer (pub/sub) | [`Telemetry::EventSubscriber`](engines/telemetry/lib/telemetry/event_subscriber.rb) em `Rails.event`, [`ErrorSubscriber`](engines/telemetry/lib/telemetry/error_subscriber.rb) em `Rails.error` | a aplicação emite eventos sem conhecer quem os grava |
| Command / Form Object | [`CategoryAssignment`](app/services/category_assignment.rb) | agrupa categorizar, criar regra e agendar o job numa operação com `save` e `errors`, como um model |
| Middleware | [`Telemetry::RequestContext`](engines/telemetry/lib/telemetry/request_context.rb) | põe o `request_id` no contexto de todo evento da requisição |

Ficaram de fora Decorator, Builder e Repository: o Active Record e os helpers já cobrem essas necessidades, e criar a camada seria abstração prematura.

### 9. Error-Driven Development

- **Erro esperado vira mensagem útil:** cada falha de parser tem uma exceção própria, traduzida para o usuário por [`Importers::FailureMessage`](app/services/importers/failure_message.rb). Exemplo: "Linha 12 não pôde ser lida: …" aponta a linha do arquivo.
- **Erro inesperado não derruba o job:** [`Imports::Process#process`](app/services/imports/process.rb#L24) registra no log a classe e a mensagem do erro e marca a importação como `failed`, então uma exceção não deixa a importação presa em `processing`.
- **Worker que morre não trava a importação:** se o processo do job morre no meio (em 2026-12-02 o banco caiu e o Solid Queue registrou `SolidQueue::Processes::ProcessPrunedError`), nenhum `rescue` roda e a importação ficaria em `processing` para sempre, sem poder ser apagada. [`Imports::FailStale`](app/services/imports/fail_stale.rb), chamado a cada 5 minutos por [`FailStaleImportsJob`](app/jobs/fail_stale_imports_job.rb), marca como `failed` as importações `pending`/`processing` sem atualização há mais de 30 minutos, com a mensagem "Processamento interrompido. Envie o arquivo de novo.", e notifica o usuário. A troca de status acontece com lock na linha, para não competir com um job que termine na mesma hora.
- **Corrida tratada pelo banco:** duas importações da mesma fatura ao mesmo tempo esbarram no índice único parcial. O `ActiveRecord::RecordNotUnique` é tratado como "fatura já importada" ([linha 40](app/services/imports/process.rb#L40)), e a importação inteira é atômica ([AD-003](.specs/STATE.md)).
- **Jobs resilientes:** `discard_on ActiveJob::DeserializationError` descarta o job se o registro foi apagado antes da execução.
- **Conferência de totais:** a fatura PDF compara o total impresso com a soma das linhas lidas ([`Importers::Result#mismatch_cents`](app/services/importers/result.rb)), e a divergência aparece na tela. Assim um bug do parser aparece na hora, sem esperar o relatório ficar errado.
- **Observabilidade:** o engine [`Telemetry`](engines/telemetry/lib/telemetry.rb) assina `Rails.event` e `Rails.error` e grava uma linha JSON por evento. O Alloy envia ao Loki, e o Grafana mostra o dashboard "Financial Control" ([`config/telemetry`](config/telemetry)). Cada evento leva `request_id` e `user_id` ([`Current`](app/models/current.rb)), e erros de job levam `job_class` e `job_id`. Uma falha ao gravar a telemetria é capturada para não gerar um loop de erros ([`EventSubscriber#emit`](engines/telemetry/lib/telemetry/event_subscriber.rb)). Detalhes em [Observabilidade](#observabilidade).
- **Aprendizado a partir de falhas:** cada mutante sobrevivente ou critério impreciso encontrado pelo verificador vira uma lição em [`.specs/LESSONS.md`](.specs/LESSONS.md). São 55 lições, e as confirmadas em duas ou mais features passam a guiar as próximas specs.

### 10. DevOps

- **Docker:** [`Dockerfile.dev`](Dockerfile.dev) (Ruby 4.0.10, poppler, Node e Chromium fixados na versão do Playwright) e [`Dockerfile`](Dockerfile) de produção com build multi-stage do Rails.
- **Configuração de ambientes:** [`compose.yaml`](compose.yaml) com `web`, `jobs`, `loki`, `alloy` e `grafana`. A configuração vem por variáveis de ambiente (`TELEMETRY_SERVICE`, `GRAFANA_PORT`). Há um banco E2E separado, ativado por `E2E=1` ([`config/database.yml`](config/database.yml)).
- **CI/CD:** [GitHub Actions](.github/workflows/ci.yml) roda em `master` e em pull requests, com cinco jobs em paralelo: `scan_ruby` (Brakeman e bundler-audit), `scan_js` (importmap audit), `lint` (RuboCop com cache), `test` (RSpec com SQLite e relatório de cobertura) e `e2e` (Playwright, guardando trace e screenshot quando falha).
- **Automação:** [`bin/e2e`](bin/e2e), [`bin/ci`](bin/ci) ([`config/ci.rb`](config/ci.rb)), [`bin/setup`](bin/setup) e Dependabot semanal.
- **Deploy:** Kamal ([`config/deploy.yml`](config/deploy.yml)), com valores privados em variáveis de ambiente e `.kamal/secrets` fora do git (modelos em [`.envrc.example`](.envrc.example) e [`.kamal/secrets.example`](.kamal/secrets.example)).

### 11. Gerenciamento de projeto

- **Escopo e planejamento:** cada ideia passou por uma discovery em [`.design`](.design), por exemplo [controle de gastos](.design/controle-de-gastos.md) e [formatos de importação](.design/formatos-de-importacao.md). Depois virou uma feature em [`.specs/features`](.specs/features), com `spec.md` (requisitos testáveis em EARS), `design.md`, `tasks.md` (tarefas atômicas, cada uma com seus requisitos) e `validation.md` (relatório do verificador). O processo é conduzido por skills de IA, descritas em [Desenvolvimento com IA](#desenvolvimento-com-ia).
- **Prioridades:** as entregas seguiram a ordem de dependência. Primeiro autenticação, contas, layout e categorias. Depois importações, categorização e relatórios (a jornada principal). Por último formatos de importação, subcategorias, filtros e gráficos, modal de categorização e telemetria.
- **Decisões arquiteturais:** [`.specs/STATE.md`](.specs/STATE.md) registra AD-001 a AD-015, cada uma com decisão, motivo, trade-off, escopo e status. As decisões substituídas continuam no registro, por exemplo AD-004 → AD-012 e AD-011 → AD-015.
- **Riscos registrados:** dependência de sistema do `pdftotext` (AD-008). Valor em centavos com sinal e mês de referência, que só mudam com reimportação total (AD-001, AD-002). Um parser com bug exige reimportar o arquivo (AD-003). Rails 8.1.4 recém-lançado com Ruby 4.0 (AD-007).
- **Backlog:** a seção Handoff de [`.specs/STATE.md`](.specs/STATE.md) lista o próximo passo (deploy) e as pendências abertas.

### 12. Arquitetura de software

- **Responsabilidades por camada:** o controller orquestra a requisição, o model cuida da persistência, das validações e dos scopes, o service tem a regra de negócio, o job dispara trabalho assíncrono e a view só exibe. Callbacks são usados só para normalizar dados (`normalizes`, `before_validation :inherit_kind_from_parent`), nunca para efeitos colaterais.
- **SOLID:**
  - *Responsabilidade única:* [`PdfText`](app/services/pdf_text.rb) só extrai texto. [`ReportFilter`](app/services/report_filter.rb) interpreta parâmetros, [`ReportHistory`](app/services/report_history.rb) consulta e [`ReportChart`](app/services/report_chart.rb) monta os dados do gráfico.
  - *Aberto/fechado:* um formato de importação novo entra por cadastro, sem alterar `Import`, `Transaction` nem os importadores ([AD-012](.specs/STATE.md)).
  - *Substituição de Liskov:* `Importers::Csv` e `Importers::Pdf` são intercambiáveis para `Imports::Process` e `ImportFormats::Preview`.
  - *Segregação de interface:* os importadores expõem só `call(path)`.
  - *Inversão de dependência:* os colaboradores são injetados pelo construtor (`importer:`, `matcher:`, `pdf_text:`, `defaults:`), então quem coordena depende da interface e não da implementação.
- **Modularização e dependências:** a telemetria é uma gem local (`engines/telemetry`, [`telemetry.gemspec`](engines/telemetry/telemetry.gemspec)) que conhece só `Rails.event` e `Rails.error`. O namespace `Importers::*` reúne parsing e formatação.
- **Baixo acoplamento:** os importadores não conhecem `Import` nem `Transaction`, só devolvem `Importers::Result`. A persistência fica em `Imports::Process`.
- **Alta coesão:** cada classe de `app/services` tem um único motivo para mudar. Por exemplo, a ordem dos relatórios muda só em `MonthlyReport`/`ReportHistory`, e as cores e limites do gráfico só em `ReportChart`.

## Desenvolvimento com IA

O projeto foi desenvolvido com o [Claude Code](https://claude.com/claude-code) como agente de programação. Todo código gerado passa pela mesma suíte de testes, pelo RuboCop, pelo Brakeman e pelo CI de qualquer outra mudança. Esta seção trata da IA usada para *construir* o projeto. A IA usada *dentro* da aplicação é outro assunto, descrito em [Formato gerado por IA](#formato-gerado-por-ia).

### Ferramentas

- **Claude Code** com os modelos Claude Opus 5.5, Claude Sonnet 5.5 e Claude Sonnet 5. Os commits feitos com o agente levam a linha `Co-Authored-By` do modelo usado (`git log`).
- **Skills** versionadas em [`.claude/skills`](.claude/skills). Elas foram instaladas por cópia e ficam travadas por hash em [`.agents/.skill-lock.json`](.agents/.skill-lock.json), então quem clona o repositório usa as mesmas instruções. O mesmo lock serve para Claude Code, Cursor e Windsurf.

### Skills

| Skill | Autor e licença | Para que foi usada | O que gerou |
|---|---|---|---|
| [`tlc-discover`](.claude/skills/tlc-discover/SKILL.md) | Tech Leads Club, CC-BY-4.0 | entrevista uma ideia ainda sem forma e decide se vale construir e como | as discoveries em [`.design`](.design) |
| [`tlc-spec-driven`](.claude/skills/tlc-spec-driven/SKILL.md) | Felipe Rodrigues (Tech Leads Club), CC-BY-4.0 | planeja e implementa cada feature em quatro fases (especificar, desenhar, quebrar em tarefas, executar), com verificador independente | `spec.md`, `design.md`, `tasks.md` e `validation.md` em [`.specs/features`](.specs/features), decisões em [`.specs/STATE.md`](.specs/STATE.md) e lições em [`.specs/LESSONS.md`](.specs/LESSONS.md) |
| [`rails-dev`](.claude/skills/rails-dev/SKILL.md) | William Calderipe | convenções de Rails: models ricos, CRUD, controllers finos, poucas dependências | o estilo do código em [`app`](app) |

### Fluxo

1. **Discovery:** a `tlc-discover` transforma a ideia num documento de design, com decisões, fluxos e esquema, em [`.design`](.design).
2. **Spec e execução:** a `tlc-spec-driven` escreve requisitos testáveis em EARS, o design e tarefas atômicas. A execução segue a `rails-dev` e gera um commit por tarefa (Conventional Commits).
3. **Verificação:** um verificador independente (quem escreveu não verifica) confere cada requisito com evidência e roda testes de mutação. O resultado fica no `validation.md` da feature.

### Onde o projeto diverge da `rails-dev`

A skill recomenda Minitest com fixtures e regra de negócio nos models. O projeto usa RSpec com FactoryBot ([AD-007](.specs/STATE.md)) e coloca a regra de negócio em [`app/services`](app/services), com colaboradores injetados pelo construtor ([Arquitetura de software](#12-arquitetura-de-software)).

## Decisões e documentação

- [`.specs/STATE.md`](.specs/STATE.md): decisões arquiteturais e estado atual.
- [`.specs/features`](.specs/features): spec, design, tarefas e validação de cada feature.
- [`.specs/LESSONS.md`](.specs/LESSONS.md): lições aprendidas.
- [`.design`](.design): discoveries que originaram as features.
