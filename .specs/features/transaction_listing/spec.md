# Transaction Listing Specification

Melhorias de uso sobre slices já entregues (categorization, imports, layout). Depende de: categorization (`/transactions`, `Transaction.filtered`), subcategories, imports.

## Problem Statement

A lista `/transactions` só filtra por mês, categoria exata e "sem categoria", e a página tem tamanho fixo. Com vários meses importados, achar uma transação por conta, trecho da descrição ou período exige rolar páginas. Além disso, criar uma importação não avisa que o processamento é assíncrono, e o ícone do app ainda é o placeholder (círculo vermelho), sem `favicon.ico`.

## Goals

- [ ] O usuário encontra uma transação combinando categoria, conta, descrição e período em uma única busca.
- [ ] O usuário escolhe ver 10, 20, 50 ou 100 transações por página, e filtros e tamanho de página sobrevivem à paginação.
- [ ] Após enviar um arquivo, o usuário sabe que a importação roda em segundo plano.
- [ ] O app tem ícone próprio na aba do navegador.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Gem de filtro (Ransack, Filterrific, has_scope) | 5 filtros simples cabem em scopes; decisão do usuário após análise |
| Ordenação por coluna | não pedido |
| Busca full-text / por relevância (pg_search) | não pedido; `unaccent` + `ILIKE` basta |
| Índice para a busca de descrição | volume de ~100 transações/mês por usuário; sem índice |
| Filtro por valor | não pedido |
| Lembrar filtros na sessão | não pedido; o estado vive na URL |
| Manifest PWA / ícones extras | só o ícone do navegador foi pedido |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Filtros por gem ou scopes | scopes em `Transaction`, sem gem | análise: Ransack 5.0.2 exige allowlist e traz magia para 5 filtros; projeto prioriza KISS/explícito | y |
| Categoria pai no filtro | inclui as transações das subcategorias diretas | coerente com o agrupamento dos relatórios | y |
| Filtro de data | intervalo `from`/`to` em `occurred_on`, limites inclusivos, cada um opcional | decisão do usuário; `month=` (`reference_month`) continua como filtro separado | y |
| Nomes dos parâmetros | `category_id`, `account_id`, `description`, `from`, `to`, `per_page` | `category_id` já existe (links do relatório) | n |
| `category_id` ou `account_id` de outro usuário ou inexistente | lista vazia com 200, sem 404 | mesmo comportamento atual de `category_id`; `/transactions` é lista, não recurso | n |
| Data inválida em `from`/`to` | o limite inválido é ignorado | mesmo critério do `month=` inválido (categorization AC 9) | n |
| `from` depois de `to` | aplicados literalmente, lista vazia | sem correção silenciosa da intenção do usuário | n |
| Descrição | contém o termo, sem diferenciar maiúsculas (`ILIKE`), `%` e `_` tratados como literais, espaços nas pontas removidos, termo em branco ignorado | mesmo critério de casamento das regras de categoria | n |
| Acento na descrição | não diferencia acento: `unaccent(description) ILIKE unaccent(termo)` via extensão `unaccent` do PostgreSQL, habilitada por migração | decisão do usuário; `unaccent` é extensão confiável (trusted) desde o PostgreSQL 13, então o usuário `financial_control` da produção a cria sem superusuário | y |
| `per_page` inválido | usa 20 | lista fechada 10/20/50/100 evita página gigante | n |
| Posição do formulário | acima da tabela, form `GET` único com filtros e "Por página" | estado todo na URL; um envio aplica tudo e volta à página 1 | n |
| `from`/`to` inválido e a mensagem de lista vazia | o limite inválido é ignorado na consulta (AC 12), mas o campo preenchido conta como filtro ativo: com lista vazia a tela mostra "Nenhuma transação encontrada para os filtros" | a mensagem diz o que o usuário digitou; a view só olha se o parâmetro veio preenchido | n |
| "Limpar filtros" e `month` | o link remove `month`, `category_id`, `account_id`, `description`, `from`, `to` e `per_page`, e mantém só `uncategorized=1` quando ativo | `month` vem de links do relatório, não do formulário; "Limpar" volta à lista completa (AC 17) | n |
| Texto do flash da importação | "Importação recebida. Ela será processada em segundo plano." | pedido do usuário; texto exato para teste (L-009) | n |
| Desenho do ícone | quadrado arredondado `#047857` (emerald-700, cor do botão primário) com "$" branco | escolha do usuário | y |
| Formatos do ícone | substitui `public/icon.svg` e `public/icon.png` (512×512) e cria `public/favicon.ico` (16/32/48) | navegadores pedem `/favicon.ico` direto | n |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Filtrar transações ⭐ MVP

**User Story**: Como usuário, quero filtrar minhas transações por categoria, conta, descrição e período para achar um lançamento sem rolar a lista.

**Why P1**: é o pedido principal; sem ele a lista não escala com vários meses importados.

**Acceptance Criteria**:

1. WHEN o usuário abre `/transactions` THEN o sistema SHALL mostrar um formulário `GET` com os campos "Categoria", "Conta", "Descrição", "De", "Até" e "Por página", um botão "Filtrar" e um link "Limpar filtros".
2. WHEN `description` é informado THEN o sistema SHALL listar só as transações cuja descrição contém o termo sem diferenciar maiúsculas ("uber" acha "UBER TRIP").
3. WHEN `description` é informado THEN o sistema SHALL ignorar acentos na comparação, nos dois sentidos ("cafe" acha "CAFÉ DA ESQUINA" e "café" acha "CAFE CENTRAL").
4. WHEN `description` contém `%` ou `_` THEN o sistema SHALL tratá-los como caracteres literais ("50%" não acha "500 REAIS").
5. IF `description` está em branco ou só tem espaços THEN o sistema SHALL ignorar o filtro de descrição.
6. WHEN `account_id` de uma conta do usuário é informado THEN o sistema SHALL listar só as transações dessa conta.
7. WHEN `category_id` de uma categoria pai é informado THEN o sistema SHALL listar as transações dessa categoria e das subcategorias dela.
8. WHEN `category_id` de uma subcategoria é informado THEN o sistema SHALL listar só as transações dessa subcategoria.
9. IF `account_id` ou `category_id` pertence a outro usuário ou não existe THEN o sistema SHALL responder 200 com a lista vazia.
10. WHEN `from` (`aaaa-mm-dd`) é informado THEN o sistema SHALL listar só transações com `occurred_on` maior ou igual a `from`.
11. WHEN `to` (`aaaa-mm-dd`) é informado THEN o sistema SHALL listar só transações com `occurred_on` menor ou igual a `to`.
12. IF `from` ou `to` não é uma data válida `aaaa-mm-dd` THEN o sistema SHALL ignorar aquele limite.
13. IF `from` é posterior a `to` THEN o sistema SHALL responder 200 com a lista vazia.
14. WHEN vários filtros são informados THEN o sistema SHALL listar só as transações que satisfazem todos eles, inclusive combinados com `uncategorized=1` e `month=`.
15. WHEN a lista é exibida com filtros THEN o sistema SHALL mostrar no formulário os valores filtrados (opção selecionada nos selects, texto e datas preenchidos).
16. IF há algum filtro de AC 2-13 ativo e nenhuma transação o satisfaz THEN o sistema SHALL mostrar "Nenhuma transação encontrada para os filtros" com o link "Limpar filtros".
17. WHEN o usuário segue "Limpar filtros" THEN o sistema SHALL abrir `/transactions` sem filtros, mantendo `uncategorized=1` se ele estava ativo.
18. The system SHALL nunca listar transação de outro usuário, com qualquer combinação de filtros.
19. The system SHALL manter a ordem `occurred_on` decrescente e, no empate, `id` decrescente.

**Independent Test**: com transações em duas contas, buscar "uber" na conta Nubank de 01/09 a 15/09 e ver só as corridas daquele período.

---

### P1: Escolher registros por página ⭐ MVP

**User Story**: Como usuário, quero escolher quantas transações ver por página para revisar um mês inteiro de uma vez ou navegar em blocos menores.

**Why P1**: pedido explícito; a página fixa obriga a paginar mesmo em meses pequenos.

**Acceptance Criteria**:

1. The system SHALL oferecer em "Por página" exatamente as opções 10, 20, 50 e 100.
2. WHEN `per_page` é 10, 20, 50 ou 100 THEN o sistema SHALL mostrar no máximo esse número de transações por página e marcar essa opção como selecionada.
3. IF `per_page` está ausente ou não é 10, 20, 50 ou 100 (ex.: `7`, `abc`, `1000`) THEN o sistema SHALL mostrar no máximo 20 transações por página com 20 selecionado.
4. WHEN a lista tem mais de uma página THEN os links de paginação SHALL preservar `per_page` e todos os filtros ativos.
5. WHEN o usuário envia o formulário (filtros ou "Por página") THEN o sistema SHALL mostrar a página 1.

**Independent Test**: com 25 transações, escolher 10 por página, ir para a página 3 e ver 5 transações com o filtro e o "10" ainda selecionados.

---

### P2: Avisar processamento em segundo plano

**User Story**: Como usuário, quero saber que a importação é processada em segundo plano para não achar que ela travou.

**Why P2**: evita confusão, mas a tela da importação já mostra o status.

**Acceptance Criteria**:

1. WHEN o usuário cria uma importação válida THEN o sistema SHALL redirecionar com 302 para a página da importação e mostrar o aviso "Importação recebida. Ela será processada em segundo plano.".
2. IF a importação é inválida THEN o sistema SHALL responder 422 com o formulário e SHALL não mostrar o aviso.

**Independent Test**: enviar um CSV válido e ver o aviso na página da importação.

---

### P3: Ícone próprio do app

**User Story**: Como usuário, quero reconhecer a aba do app pelo ícone.

**Why P3**: cosmético.

**Acceptance Criteria**:

1. The system SHALL servir `public/icon.svg` como quadrado de cantos arredondados preenchido com `#047857` e um "$" branco, sem o círculo vermelho anterior.
2. WHEN o navegador pede `GET /favicon.ico` THEN o sistema SHALL responder 200 com um ícone ICO contendo os tamanhos 16, 32 e 48 px.
3. WHEN o navegador pede `GET /icon.png` THEN o sistema SHALL responder 200 com um PNG 512×512 do mesmo desenho.
4. The system SHALL incluir no layout `<link rel="icon" href="/favicon.ico" sizes="any">`, mantendo os links de `icon.png`, `icon.svg` e `apple-touch-icon`.

**Independent Test**: abrir o app e ver o "$" verde na aba.

---

## Edge Cases

- IF `page` passa da última página THEN o sistema SHALL mostrar a lista vazia com o aviso de AC 16 (com filtros) ou "Nenhuma transação encontrada" (sem filtros).
- IF `category_id` é de uma categoria pai sem subcategorias THEN o sistema SHALL listar só as transações dela.
- WHEN `from` e `to` são o mesmo dia THEN o sistema SHALL listar as transações daquele dia.

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| FILT-01 | P1: Filtrar (AC 1, 15, 17) | Tasks | Implementing |
| FILT-02 | P1: Filtrar (AC 2-5) | Tasks | Implementing |
| FILT-03 | P1: Filtrar (AC 6, 9 conta) | Tasks | Implementing |
| FILT-04 | P1: Filtrar (AC 7-9 categoria) | Tasks | Implementing |
| FILT-05 | P1: Filtrar (AC 10-13) | Tasks | Implementing |
| FILT-06 | P1: Filtrar (AC 14, 18, 19) | Tasks | Implementing |
| FILT-07 | P1: Filtrar (AC 16) | Tasks | Implementing |
| PAGE-01 | P1: Por página (AC 1-3) | Tasks | Implementing |
| PAGE-02 | P1: Por página (AC 4-5) | Tasks | Implementing |
| IMPF-01 | P2: Aviso (AC 1-2) | Tasks | Implementing |
| ICON-01 | P3: Ícone (AC 1-3) | Tasks | Implementing |
| ICON-02 | P3: Ícone (AC 4) | Tasks | Implementing |

**Coverage:** 12 total, 12 mapped to tasks, 0 unmapped ✅

---

## Success Criteria

- [ ] Qualquer combinação dos 5 filtros + `per_page` responde em uma requisição e sobrevive à paginação.
- [ ] Zero transações de outro usuário em qualquer filtro (spec de request com dois usuários).
- [ ] `GET /favicon.ico` responde 200.
