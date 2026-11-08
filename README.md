# README

This README would normally document whatever steps are necessary to get the
application up and running.

Things you may want to cover:

* Ruby version

* System dependencies

* Configuration

* Database creation

* Database initialization

* How to run the test suite

* Services (job queues, cache servers, search engines, etc.)

* Deployment instructions

* ...

## Testes

Tudo roda no container `web`.

```bash
docker compose run --rm web bundle exec rspec                      # unidade e request
docker compose run --rm -e RAILS_ENV=test -e E2E=1 web bin/rails db:prepare   # uma vez: banco financial_control_e2e
docker compose run --rm web bin/e2e                                # navegador (instala dependências e sobe o servidor sozinho)
docker compose run --rm web bin/e2e imports                        # um arquivo
```

Os testes de navegador ficam em `e2e/playwright/e2e`. Use `bin/e2e` (ou `cd e2e && npx playwright test`): rodar `npx playwright test` na raiz ou um `playwright` global dá "No tests found". Dados de teste vêm de `e2e/app_commands` (cypress-on-rails): `appFactories` chama as factories de `spec/factories`, e `appScenario` roda um arquivo de `e2e/app_commands/scenarios`. Falhas deixam screenshot e trace em `e2e/test-results` (`npx playwright show-trace <arquivo>`).
