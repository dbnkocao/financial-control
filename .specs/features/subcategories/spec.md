# Subcategories Specification

Fonte: `.design/controle-de-gastos.md` › Category (Key decision 5, inalterada: relatórios só somam categorias `expense`). Reverte `.specs/features/categories/spec.md` › Out of Scope, linha "Subcategorias / hierarquia — não pedido" (decisão de Daniel, 2026-09-30). Depende de: categories, category_rules, transactions, reports.

## Problem Statement

Hoje `Category` é uma lista plana por `kind`. Daniel quer agrupar categorias relacionadas sob uma categoria-mãe (ex.: "Alimentação" com "Mercado" e "Restaurante" dentro), pra categorizar com mais precisão sem perder a visão agrupada no relatório.

## Goals

- [ ] Uma categoria pode ter uma categoria-mãe (1 nível só), com o tipo sempre herdado dela.
- [ ] Uma subcategoria com gasto aparece como linha própria, indentada sob a mãe, em `/categories`, no relatório mensal e no histórico.
- [ ] A categoria-mãe continua utilizável diretamente numa transação mesmo tendo subcategorias.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Mais de 1 nível (subcategoria de subcategoria) | decisão de Daniel — mantém o modelo, o relatório e o matcher simples |
| Subcategoria com tipo (`kind`) diferente da mãe | decisão de Daniel — sempre herda, nunca escolhe o próprio |
| Total da mãe somando as subcategorias no relatório | decisão de Daniel — cada uma aparece na própria linha, nunca soma dentro da linha de outra |
| Subcategorias padrão criadas no cadastro (`DefaultCategories`) | não pedido; os 13 padrões continuam todos top-level, subcategorias são só o usuário quem cria |
| Nome de subcategoria repetido entre categorias-mãe diferentes | a unicidade de `name` continua por usuário inteiro (como já é hoje), não por categoria-mãe |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | --------------- | --------- | ---------- |
| Apagar categoria-mãe com subcategorias | apaga em cascata: subcategorias somem junto, e as transações de todas (mãe + subcategorias) voltam pra "Sem categoria" | evita um passo extra pra apagar cada subcategoria primeiro; a ação já pede confirmação hoje, só o texto da confirmação avisa da cascata | y (aceito no plano) |
| Reparent depois de criada | editável: uma categoria top-level pode virar subcategoria, e uma subcategoria pode trocar de mãe — validação bloqueia só a combinação que criaria 2 níveis | mesma mutabilidade que `kind` já tem hoje (PATCH aceita mudar o tipo livremente) | y (aceito no plano) |
| Linha da categoria-mãe no relatório quando só a subcategoria tem gasto no período | a mãe aparece mesmo assim, com a célula do mês em branco (sem valor, sem link) — serve só de cabeçalho pra a subcategoria indentada abaixo não ficar solta | uma linha "— Mercado" sozinha, sem nenhuma "Alimentação" acima, não dá contexto de que é uma subcategoria de quê | n |
| Rótulo da subcategoria nos selects (regras, transações, mãe no formulário) | `"— <nome>"` (travessão e espaço antes do nome), listada logo depois da mãe | `<option>` de HTML não indenta; o travessão marca visualmente sem precisar de CSS | n |
| `kind` submetido no formulário de uma subcategoria | sempre sobrescrito pelo `kind` da mãe, mesmo que o formulário mande outro valor | o tipo herdado é meio de defesa, não só de UI — o campo fica escondido na tela (decisão de Daniel: sempre herda), mas o servidor não pode confiar só nisso | y (decorre da decisão "tipo herdado") |
| `kind` da mãe muda depois de ter subcategorias | cascade: todas as subcategorias dela mudam de tipo junto, na mesma operação | mantém a garantia "subcategoria sempre tem o tipo da mãe" também depois de editar, não só na criação | n |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Criar subcategoria ⭐ MVP

**User Story**: Como usuário, quero escolher uma categoria-mãe ao criar uma categoria, pra agrupar categorias relacionadas.

**Why P1**: é a base de tudo — sem isso não existe subcategoria pra aparecer em lugar nenhum.

**Acceptance Criteria**:

1. WHEN o usuário envia `POST /categories` com `parent_id` de uma categoria top-level do próprio usuário THEN o sistema SHALL gravar a categoria com esse `parent_id` e com `kind` igual ao da mãe, ignorando qualquer `kind` enviado no formulário, e redirecionar (302) para `/categories`.
2. WHEN `parent_id` vem em branco THEN o sistema SHALL gravar a categoria como top-level (comportamento de hoje, inalterado), usando o `kind` enviado.
3. IF `parent_id` aponta pra uma categoria que já é subcategoria (tem `parent_id` preenchido) THEN o sistema SHALL responder 422 com "Categoria-mãe não pode ser uma subcategoria" no campo `parent_id` e SHALL não gravar.
4. IF `parent_id` aponta pra outro usuário ou não existe THEN o sistema SHALL responder 404 e SHALL não gravar.
5. The system SHALL listar em `/categories/new` as categorias-mãe elegíveis como as categorias top-level do usuário da sessão, ordenadas por nome.

**Independent Test**: criar "Alimentação" (top-level, despesa), depois criar "Mercado" com `parent_id` de "Alimentação" e ver "Mercado" com `kind` despesa sem escolher isso no formulário.

---

### P1: Editar categoria-mãe (reparent) ⭐ MVP

**User Story**: Como usuário, quero poder mudar a categoria-mãe de uma categoria depois de criada, pra corrigir um agrupamento errado.

**Why P1**: junto com Criar, é o que torna a hierarquia editável, não só definida na criação.

**Acceptance Criteria**:

1. WHEN o usuário envia `PATCH /categories/:id` com um `parent_id` novo e válido (top-level, do próprio usuário, sem ser a própria categoria) THEN o sistema SHALL salvar o novo `parent_id`, atualizar o `kind` para o da nova mãe e redirecionar (302) para `/categories`.
2. IF `parent_id` é a própria categoria THEN o sistema SHALL responder 422 com "Categoria-mãe não pode ser a própria categoria" no campo `parent_id` e SHALL não gravar.
3. IF a categoria já tem subcategorias (uma ou mais) E o formulário tenta dar um `parent_id` a ela THEN o sistema SHALL responder 422 com "Não pode virar subcategoria porque já tem subcategorias" no campo `parent_id` e SHALL não gravar.
4. WHEN o `kind` de uma categoria-mãe muda (com ou sem `parent_id` mudando junto) THEN o sistema SHALL atualizar o `kind` de todas as subcategorias dela pro mesmo valor, na mesma requisição.
5. IF `parent_id` aponta pra uma subcategoria (categoria com `parent_id` preenchido) THEN o sistema SHALL responder 422 com "Categoria-mãe não pode ser uma subcategoria" no campo `parent_id` e SHALL não gravar.

**Independent Test**: criar "Mercado" sem mãe, editar dando `parent_id` de "Alimentação", ver "Mercado" virar subcategoria com o `kind` de "Alimentação".

---

### P1: Apagar categoria-mãe em cascata ⭐ MVP

**User Story**: Como usuário, quero apagar uma categoria-mãe e ter certeza do que acontece com as subcategorias e as transações dela.

**Why P1**: sem isso apagar uma mãe deixaria subcategorias órfãs ou falharia por causa da constraint do banco.

**Acceptance Criteria**:

1. WHEN o usuário apaga uma categoria-mãe THEN o sistema SHALL apagar as subcategorias dela junto, zerar `category_id` e `category_source` de toda transação da mãe e de cada subcategoria, e redirecionar (303) para `/categories`.
2. WHEN o usuário apaga uma subcategoria (sozinha, sem afetar a mãe) THEN o sistema SHALL zerar `category_id` e `category_source` só das transações dela, sem tocar na mãe nem nas transações da mãe.
3. The system SHALL mostrar, na lista, o texto de confirmação "Apagar a categoria #{nome}? As subcategorias dela também são apagadas, e as transações de todas voltam para Sem categoria." antes de apagar uma categoria que tem subcategorias; e o texto de hoje ("Apagar a categoria #{nome}? As transações dela voltam para Sem categoria.") pra quem não tem.
4. IF a categoria-mãe tem `CategoryRule` próprias (não das subcategorias) THEN o sistema SHALL apagá-las junto (comportamento de hoje, inalterado); o mesmo vale pras regras das subcategorias apagadas na cascata.

**Independent Test**: criar "Alimentação" com a subcategoria "Mercado", categorizar uma transação em cada uma, apagar "Alimentação" e ver as duas transações em "Sem categoria" e "Mercado" sumir da lista.

---

### P1: Listagem indentada em Categorias ⭐ MVP

**User Story**: Como usuário, quero ver as subcategorias agrupadas visualmente sob a mãe na lista de categorias.

**Why P1**: é onde o usuário gerencia a hierarquia que acabou de criar.

**Acceptance Criteria**:

1. The system SHALL listar em `/categories` as categorias top-level do usuário, ordenadas por `kind` e depois por nome (como hoje), e logo abaixo de cada uma, indentadas, as subcategorias dela ordenadas por nome.
2. The system SHALL mostrar o nome da subcategoria com o prefixo "— " (travessão e espaço) na coluna Nome, e o `kind_label` dela normalmente na coluna Tipo.
3. WHEN a paginação corta a lista THEN o sistema SHALL paginar por categoria-mãe (20 por página, como as outras listagens), sem separar uma mãe de suas subcategorias entre páginas diferentes.
4. The system SHALL mostrar "Editar"/"Apagar" pra cada subcategoria, do mesmo jeito que pra categorias top-level.

**Independent Test**: com mais de 20 categorias-mãe cadastradas, conferir que a página 1 mostra 20 grupos completos (mãe + subcategorias dela), nunca uma mãe na página 1 com uma subcategoria dela vazando pra página 2.

---

### P1: Subcategoria nos seletores de Regras e Transações ⭐ MVP

**User Story**: Como usuário, quero poder escolher uma subcategoria ao criar uma regra ou categorizar uma transação manualmente, não só categorias top-level.

**Why P1**: sem isso, criar a subcategoria não serve pra nada na prática — regras e categorização manual são o uso real.

**Acceptance Criteria**:

1. The system SHALL listar, no `<select>` de categoria em `/category_rules/new`, `/category_rules/:id/edit` e na categorização manual de transação, todas as categorias do usuário (top-level e subcategorias), na mesma ordem de `/categories` (mãe, depois suas subcategorias), com o nome da subcategoria prefixado por "— ".
2. WHEN o usuário escolhe uma subcategoria numa regra ou numa categorização manual THEN o sistema SHALL gravar exatamente essa subcategoria em `category_id` (nunca a mãe dela), do mesmo jeito que grava qualquer `category_id` hoje.

**Independent Test**: criar uma regra apontando pra "— Mercado" e ver uma transação com "Mercado" na descrição ganhar `category_id` de "Mercado", não de "Alimentação".

---

### P1: Subcategoria no relatório mensal e no histórico ⭐ MVP

**User Story**: Como usuário, quero ver o gasto de cada subcategoria separado no relatório, sem perder a visão de qual categoria-mãe ela pertence.

**Why P1**: é o motivo de existir a feature — sem isso, criar subcategorias não muda o que o usuário mais olha no app.

**Acceptance Criteria**:

1. WHEN uma subcategoria tem gasto num mês THEN o sistema SHALL mostrar essa subcategoria como sua própria linha no relatório mensal (`MonthlyReport`) e no histórico (`ReportHistory`), com o nome prefixado por "— ", indentada logo abaixo da linha da categoria-mãe.
2. WHEN a categoria-mãe tem gasto direto no mesmo mês (transações categorizadas nela, não nas subcategorias) THEN o sistema SHALL mostrar o valor da mãe e o de cada subcategoria em linhas separadas, nunca somados numa linha só.
3. IF a categoria-mãe não tem nenhuma transação própria no mês mas alguma subcategoria dela tem THEN o sistema SHALL mostrar a linha da mãe mesmo assim, com a célula do mês em branco (sem valor, sem link), só pra dar contexto às subcategorias indentadas abaixo.
4. IF nem a mãe nem nenhuma subcategoria dela tem gasto no período THEN o sistema SHALL não mostrar nenhuma linha pra elas (comportamento de hoje, inalterado).
5. The system SHALL manter o total do mês (`total_cents`/coluna Total) como a soma de todas as linhas mostradas, mãe e subcategorias juntas, sem contar a mãe duas vezes.
6. WHEN o usuário clica no valor de uma linha de subcategoria no relatório THEN o sistema SHALL levar pra `/transactions` filtrado só pelas transações daquela subcategoria (comportamento de `spending_transactions_path` hoje, sem mudança, já que subcategoria é só mais um `category_id`).

**Independent Test**: importar um mês com transações em "Alimentação" (mãe, direto) e "Mercado" (subcategoria dela), ver as duas linhas separadas no relatório do mês e no histórico, com o total do mês batendo a soma das duas.

---

## Edge Cases

- IF o usuário tenta escolher a própria categoria como mãe dela mesma THEN o sistema SHALL responder 422 (User Story "Editar categoria-mãe", AC 2).
- IF o usuário tenta escolher uma subcategoria de outro usuário como mãe THEN o sistema SHALL responder 404 (mesma convenção de AD-005 em todo o resto do app).
- IF uma categoria-mãe tem subcategoria mas nenhuma transação em nenhuma delas no mês corrente THEN nem a mãe nem a subcategoria aparecem no relatório daquele mês (Edge Case análogo à AC 4 da User Story de relatório).
- WHEN o usuário apaga só uma subcategoria (a mãe continua existindo, com ou sem outras subcategorias) THEN a mãe e as transações dela SHALL continuar intactas (User Story "Apagar categoria-mãe em cascata", AC 2).

## Implicit-Requirement Sweep

- Input validation & bounds: `parent_id` inválido (auto-referência, subcategoria como mãe, 2 níveis) — User Stories "Criar" AC 3-4, "Editar" AC 2-3, 5.
- Failure / partial-failure states: nenhuma escrita parcial — `parent_id`/`kind` inválidos impedem o `save`/`update` inteiro, igual a qualquer validação de `ActiveRecord` hoje.
- Idempotency / retry / duplicate handling: N/A because apagar em cascata é idempotente por natureza (apagar de novo um registro que já não existe responde 404, igual hoje pra qualquer registro).
- Auth boundaries & rate limits: `parent_id` de outro usuário → 404 (Edge Case); resto herda AD-005, inalterado.
- Concurrency / ordering: N/A because não há nenhuma operação concorrente nova — apagar em cascata roda numa única transação de banco, como `CategoryRemoval` já faz hoje.
- Data lifecycle / expiry: apagar mãe apaga subcategorias e descategoriza transações de ambas (User Story "Apagar categoria-mãe em cascata").
- Observability: N/A because nenhum log novo é pedido; o app não loga eventos de domínio hoje.
- External-dependency failure: N/A because a feature é só CRUD e agregação dentro do próprio banco, sem chamada externa.
- State-transition integrity: `kind` da subcategoria nunca diverge do da mãe, nem na criação nem depois de editar a mãe (User Stories "Criar" AC 1, "Editar" AC 4).

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| SUB-01 | P1: Criar - AC 1 | Execute | Verified |
| SUB-02 | P1: Criar - AC 2 | Execute | Verified |
| SUB-03 | P1: Criar - AC 3 | Execute | Verified |
| SUB-04 | P1: Criar - AC 4 | Execute | Verified |
| SUB-05 | P1: Criar - AC 5 | Execute | Verified |
| SUB-06 | P1: Editar - AC 1 | Execute | Verified |
| SUB-07 | P1: Editar - AC 2 | Execute | Verified |
| SUB-08 | P1: Editar - AC 3 | Execute | Verified |
| SUB-09 | P1: Editar - AC 4 | Execute | Verified |
| SUB-10 | P1: Editar - AC 5 | Execute | Verified |
| SUB-11 | P1: Apagar em cascata - AC 1 | Execute | Verified |
| SUB-12 | P1: Apagar em cascata - AC 2 | Execute | Verified |
| SUB-13 | P1: Apagar em cascata - AC 3 | Execute | Verified |
| SUB-14 | P1: Apagar em cascata - AC 4 | Execute | Verified |
| SUB-15 | P1: Listagem indentada - AC 1 | Execute | Verified |
| SUB-16 | P1: Listagem indentada - AC 2 | Execute | Verified |
| SUB-17 | P1: Listagem indentada - AC 3 | Execute | Verified |
| SUB-18 | P1: Listagem indentada - AC 4 | Execute | Verified |
| SUB-19 | P1: Seletores de Regras/Transações - AC 1 | Execute | Verified |
| SUB-20 | P1: Seletores de Regras/Transações - AC 2 | Execute | Verified |
| SUB-21 | P1: Relatório mensal e histórico - AC 1 | Execute | Verified |
| SUB-22 | P1: Relatório mensal e histórico - AC 2 | Execute | Verified |
| SUB-23 | P1: Relatório mensal e histórico - AC 3 | Execute | Verified |
| SUB-24 | P1: Relatório mensal e histórico - AC 4 | Execute | Verified |
| SUB-25 | P1: Relatório mensal e histórico - AC 5 | Execute | Verified |
| SUB-26 | P1: Relatório mensal e histórico - AC 6 | Execute | Verified |
| SUB-27 | Edge Cases - auto-referência | Execute | Verified |
| SUB-28 | Edge Cases - mãe de outro usuário | Execute | Verified |
| SUB-29 | Edge Cases - sem gasto em nenhuma | Execute | Verified |
| SUB-30 | Edge Cases - apagar só a subcategoria | Execute | Verified |

**ID format:** `SUB-[NUMBER]`

**Status values:** Pending → In Design → In Tasks → Implementing → Verified

**Coverage:** 30 total, 0 mapped to tasks, 30 unmapped ⚠️ (mapeamento acontece na fase Tasks)

---

## Success Criteria

- [ ] Criar "Alimentação" (mãe) e "Mercado"/"Restaurante" (subcategorias) e categorizar transações reais nas três sem nenhum passo manual extra além de escolher a mãe no formulário.
- [ ] O relatório mensal e o histórico mostram "Mercado"/"Restaurante" como linhas próprias indentadas sob "Alimentação", com o total do mês batendo a soma de todas.
- [ ] Apagar "Alimentação" leva "Mercado" e "Restaurante" junto, e todas as transações das três voltam para "Sem categoria" numa cascata só.
