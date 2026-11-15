# STATE

## Decisions

Origem: `.design/controle-de-gastos.md` (confirmado por Daniel em 2026-09-24). Só entram aqui as decisões que atravessam slices e custam caro para reverter depois que houver histórico.

### AD-001
- **Decision**: Valor de toda `Transaction` é inteiro em centavos com sinal: negativo é saída, positivo é entrada, em todas as fontes.
- **Reason**: relatórios e regras nunca precisam olhar a fonte para interpretar o sinal; cada importador converte uma vez.
- **Trade-off**: cada importador de fatura precisa inverter o sinal da compra; mudar depois exige reimportar tudo.
- **Scope**: imports, categorization, reports
- **Date**: 2026-09-24
- **Status**: active

### AD-002
- **Decision**: Toda `Transaction` tem `reference_month` (sempre dia 1) e relatórios agrupam só por ele; parcela usa o mês de vencimento da fatura, o resto usa o mês de `occurred_on`.
- **Reason**: parcela de compra antiga precisa cair no mês em que foi cobrada; a data original fica em `occurred_on`.
- **Trade-off**: compra à vista no cartão e parcela seguem regras diferentes; mudar depois exige reimportar tudo.
- **Scope**: imports, reports, categorization (filtro `month=`)
- **Date**: 2026-09-24
- **Status**: active

### AD-003
- **Decision**: Um `Import` grava todas as suas transações ou nenhuma; deduplicação é por `external_id` na conta corrente e por (`account_id`, `statement_due_on`) com um único `Import` `completed` na fatura, sem deduplicação por linha na fatura.
- **Reason**: a conta paga as faturas e extratos se sobrepõem; reimportar é apagar o `Import` e enviar de novo, então não há tabela de staging.
- **Trade-off**: um bug de parser exige reimportar o arquivo; duas compras idênticas no mesmo dia continuam legítimas.
- **Scope**: imports
- **Date**: 2026-09-24
- **Status**: active

### AD-004
- **Decision**: Um importador por `Account#kind`, todos com a mesma saída normalizada (data, descrição, centavos, mês de referência, `external_id` opcional, vencimento opcional).
- **Reason**: novo banco (Itaú, conta XP) entra como novo `kind` + novo importador sem tocar `Import`, `Transaction` nem regras.
- **Trade-off**: `kind` de uma `Account` é imutável depois de criado.
- **Scope**: accounts, imports
- **Date**: 2026-09-24
- **Status**: superseded by AD-012

### AD-005
- **Decision**: Todo dado pertence a um usuário e é acessado a partir do usuário da sessão (via `Account`, `Category`, `CategoryRule`); registro de outro usuário responde 404.
- **Reason**: isolamento sem autorização explícita por papel; um usuário por conjunto de dados.
- **Trade-off**: sem compartilhamento (família, casal) sem remodelar a posse.
- **Scope**: todos os slices
- **Date**: 2026-09-24
- **Status**: active

### AD-006
- **Decision**: Autenticação usa o gerador nativo do Rails e `has_secure_password`, sem gem; processamento assíncrono usa Solid Queue; interface é monolito Hotwire/Stimulus.
- **Reason**: restrição do curso da pós.
- **Trade-off**: cadastro (`/registration`) é escrito à mão, o gerador não o cria.
- **Scope**: todos os slices
- **Date**: 2026-09-24
- **Status**: active

### AD-007
- **Decision**: Ruby 4.0.7, Rails 8.1.4, PostgreSQL, Solid Queue e Solid Cable (defaults do Rails 8.1), RSpec para unidade/request e Playwright só na jornada principal (a parte do Playwright foi trocada por AD-015 em 2026-11-08).
- **Reason**: restrição do curso (versão estável segura mais recente em 2026-09-24); PostgreSQL já é a base das regras de CLI do projeto e suporta o índice único parcial de AD-003.
- **Trade-off**: Rails 8.1.4 saiu em 2026-09-24; compatibilidade com Ruby 4.0 é confirmada no primeiro boot (tarefa de setup).
- **Scope**: todos os slices
- **Date**: 2026-09-24
- **Status**: active

### AD-008
- **Decision**: Texto de PDF é extraído por `pdftotext -layout` (poppler-utils), chamado só por `PdfText`.
- **Reason**: extraiu as duas amostras linha a linha e os totais conferem; `pdf-reader` não foi testado com as amostras.
- **Trade-off**: dependência de sistema no Dockerfile, no CI e na máquina de desenvolvimento.
- **Scope**: imports, deploy
- **Date**: 2026-09-24
- **Status**: active

### AD-009
- **Decision**: Desenvolvimento todo em Docker Compose: serviço `db` (`postgres:17`) e serviço `web` (`Dockerfile.dev`, `ruby:4.0.7-slim`, com `libpq-dev` e `poppler-utils`), código montado em `/app` e gems num volume nomeado. Todo comando Rails, RSpec, RuboCop e Brakeman roda via `docker compose run --rm web ...`.
- **Reason**: pedido de Daniel (2026-09-25); o host não precisa de `libpq-dev`, `poppler-utils` nem de Ruby, e o ambiente fica igual em qualquer máquina.
- **Trade-off**: cada comando paga a partida de um container; o `Dockerfile` de produção gerado pelo Rails fica separado do `Dockerfile.dev`.
- **Scope**: todos os slices
- **Date**: 2026-09-25
- **Status**: active

### AD-010
- **Decision**: Visual com Tailwind puro via `tailwindcss-rails` (sem Node). Componentes reutilizáveis são helpers `*_tag` com partial em `app/views/components/`, sem daisyUI, ViewComponent nem CSS próprio por tela. A slice extra `layout` roda entre accounts e categories.
- **Reason**: pedido de Daniel (2026-09-25); fazer agora evita reestilizar as views das 4 slices seguintes perto do prazo.
- **Trade-off**: um passo de build de CSS (watcher no desenvolvimento e build antes dos testes e do deploy); as classes de utilidade ficam nas partials, não em folhas de estilo.
- **Scope**: layout, categories, imports, categorization, reports
- **Date**: 2026-09-25
- **Status**: active

### AD-011
- **Decision**: A jornada Playwright é um RSpec system spec em `spec/system`, com `capybara-playwright-driver` e Chromium headless. Ela roda no container `web` com `docker compose run --rm web bundle exec rspec spec/system`. `Dockerfile.dev` instala Node e `playwright@1.63.0`, a versão de `Playwright::COMPATIBLE_PLAYWRIGHT_VERSION` do gem.
- **Reason**: um runner só (RSpec), o banco de teste com limpeza transacional e o importador rodando via `perform_enqueued_jobs`, sem servidor separado nem `package.json`.
- **Trade-off**: a imagem de desenvolvimento cresce com Node e Chromium; subir o gem `playwright-ruby-client` exige subir a versão do `playwright` no `Dockerfile.dev` junto.
- **Scope**: reports, deploy
- **Date**: 2026-09-26
- **Status**: superseded by AD-015

### AD-012
- **Decision**: O importador é escolhido pelo `file_type` (`csv`/`pdf`) de um `ImportFormat` cadastrado pelo usuário, não por `Account#kind`. `Importers::Csv` e `Importers::Pdf` são genéricos, guiados por regex e colunas gravadas em `import_formats`; `Account` referencia um `ImportFormat` em vez de um enum fixo.
- **Reason**: demonstrar, na banca da pós, que um formato de importação novo entra por cadastro sem código nem deploy (`.design/formatos-de-importacao.md`, confirmado por Daniel em 2026-09-28).
- **Trade-off**: o comportamento continua um vocabulário fechado em código (`sign`, `amount_format`, grupos nomeados) — um formato que precise de lógica fora desse vocabulário ainda exige código novo; validação de regex e de grupos nomeados fica mais cara que validar um enum.
- **Scope**: accounts, imports (importadores substituídos: `Importers::NubankChecking`, `NubankCard`, `XpCard` saem de existir)
- **Date**: 2026-09-28
- **Status**: active

### AD-013
- **Decision**: Categorias ganham hierarquia de exatamente 1 nível (`Category belongs_to :parent, class_name: "Category"`, sem aninhar subcategoria de subcategoria). O `kind` de uma subcategoria é sempre herdado do pai — nunca escolhido de forma independente — e uma mudança de `kind` no pai é propagada às subcategorias na mesma request.
- **Reason**: pedido explícito de Daniel ("Vamos criar a opção de subcategorias no sistema"), revertendo a linha "Subcategorias / hierarquia — não pedido" de `.specs/features/categories/spec.md:19`. As 4 decisões (1 nível, linha própria indentada no relatório, kind herdado, mãe continua usável diretamente) foram confirmadas por Daniel via AskUserQuestion, todas optando pela recomendação.
- **Trade-off**: um usuário que queira 2+ níveis (ex.: Mercado → Supermercado → Hortifruti) não tem suporte; a validação de 1 nível bloqueia isso explicitamente, exigindo uma decisão nova (e possivelmente uma migração de dados) se o pedido aparecer depois.
- **Scope**: categories, category_rules, transactions (seletor), reports (`MonthlyReport`, `ReportHistory`)
- **Date**: 2026-09-29
- **Status**: active

### AD-014
- **Decision**: Monitoramento só em desenvolvimento. O engine `Telemetry` (Rails::Engine, gem local em `engines/telemetry`) assina `Rails.event` e `Rails.error`. Ele escreve uma linha JSON por evento em `log/telemetry/<TELEMETRY_SERVICE>.jsonl`, ignorando os eventos só de debug. O Grafana Alloy envia essas linhas ao Loki, só com os labels de índice `service` e `name`, e retenta sem limite. O Grafana tem o datasource e o dashboard "Financial Control" provisionados. Toda config de telemetria é fixada numa cópia revisada em `spec/fixtures/files/telemetry/`.
- **Reason**: monitoramento estudado na pós; Daniel quis experimentar o Grafana e confirmou a discovery `.design/monitoramento-grafana.md` em 2026-10-21. O Rails 8.1 já emite os eventos de requisição e de job e reporta as exceções, então o engine só serializa.
- **Trade-off**: o formato da linha é o contrato com o dashboard: renomear um campo exige reescrever as consultas. Não há métricas, traces, alertas nem produção. Mudar uma config de telemetria exige atualizar a cópia fixada junto.
- **Scope**: telemetry (engine, `compose.yaml`, `config/telemetry/`, `Current`, os dois Dockerfiles)
- **Date**: 2026-10-22
- **Status**: active

### AD-015
- **Decision**: Os testes de navegador usam a biblioteca Node `@playwright/test` (TypeScript) em `e2e/`, com o próprio `package.json` (versão fixada em 1.63.0, a dos browsers do `Dockerfile.dev`). O `webServer` do Playwright sobe `bin/rails server -p 5017` com `RAILS_ENV=test E2E=1`. Esse servidor usa o banco `financial_control_e2e`, roda jobs `:inline` e expõe `/__e2e__/command` (gem `cypress-on-rails`), que só existe com `E2E=1`. Os comandos ficam em `e2e/app_commands`: `clean` (trunca tabelas, limpa cache e e-mails), `factory_bot` (as factories de `spec/factories`), `last_email` e `scenarios/*`. O `eval` gerado pela gem foi removido. Os testes rodam em série (`workers: 1`) e cobrem todas as telas; os specs Capybara de `spec/system` foram portados e removidos.
- **Reason**: pedido de Daniel em 2026-11-08 ("Quero usar a biblioteca playwright do node, e não os testes de sistema do rails"), com cobertura de todas as funções. Ele escolheu `cypress-on-rails` para criar dados, migrar e remover os specs Capybara e TypeScript.
- **Trade-off**: dois runners (RSpec e Playwright) e um `package-lock.json`; o servidor E2E é outro processo, então não há rollback transacional nem cobertura SimpleCov dos testes de navegador. O alias `*_id` do FactoryBot não serve para `account` (a factory cria outro usuário), então setups com associações vão para `scenarios/` em Ruby. Subir `@playwright/test` exige subir o `playwright` do `Dockerfile.dev` junto.
- **Scope**: todos os slices (testes), CI (job `e2e`), `config/database.yml`, `config/environments/test.rb`
- **Date**: 2026-11-08
- **Status**: active

### AD-016
- **Decision**: Todo `Import` pertence a um `User` por `imports.user_id` (NOT NULL + FK), e `imports.account_id` aceita nulo. `User has_many :imports` é direto, não mais `through: :accounts`. Um `Import` sem conta existe só pelo caminho da IA (`new_account_name`), e todo `Import` `completed` tem conta.
- **Reason**: um `Import` gerado por IA que falhou nunca terá conta e ainda precisa aparecer e poder ser apagado (`.design/formato-com-ia.md` Key decision 2, confirmado por Daniel em 2026-11-09).
- **Trade-off**: desfazer exige que todo `Import` volte a ter conta (apagar os de IA que falharam). O escopo de AD-005 para `imports` passa a ser direto pelo usuário.
- **Scope**: imports, import_format_ai
- **Date**: 2026-11-15
- **Status**: active

## Handoff

- **Updated**: 2026-10-22
- **Done**: feature `telemetry` (`.design/monitoramento-grafana.md` → `.specs/features/telemetry/`). Foram T1–T5 mais a emenda de debug events e as correções de 6 rodadas do Verifier, que terminou em PASS (32/32 ACs; 29/29 mutantes não equivalentes mortos; queda de 8 min do Loki sem perda). O relatório está em `.specs/features/telemetry/validation.md`. A suíte tem 722 exemplos, 0 falhas; rubocop e `bundle exec brakeman` limpos. Merge fast-forward em `master` e push para `origin` em 2026-10-22 (`47a8e2f`).
- **CI (2026-10-22)**: `.github/workflows/ci.yml` dispara em `master` e em PRs, e ganhou os jobs `test` (RSpec sem `spec/system`, Postgres 17 como service, `poppler-utils`) e `system_test` (Node 24, `playwright@1.63.0` + Chromium, screenshots de falha em `tmp/capybara` como artifact). Brakeman foi para 8.1.0, mantendo o `--ensure-latest`. Os dois jobs foram ensaiados num container `ruby:4.0.7` limpo: 711 e 11 exemplos, 0 falhas.
- **Next step**: ver o primeiro run do CI no GitHub (o `gh` local está logado em outra conta, sem acesso ao repositório); depois, o deploy.
- **Blockers**: none
- **Notes**:
  - Porta 3001 ocupada nesta máquina pelo `agronomo-web`; subir com `GRAFANA_PORT=3030 docker compose up -d`.
  - `bin/brakeman` sai com 5 só por exigir a versão 8.1.0 (`--ensure-latest`, pré-existente; branch do dependabot aberto).
  - Lições candidatas L-039..L-055 registradas pelo Verifier (`.specs/LESSONS.md`).
  - Pendências antigas (IMP-36, valores reais no histórico do git, CI em `main`) continuam abertas.
- **Branch**: `master` (o branch `telemetry` ficou local, já incorporado)
