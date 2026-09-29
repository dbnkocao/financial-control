# Design: Subcategorias

## Architecture Overview

Um nível de hierarquia é adicionado a `Category` via auto-relacionamento (`parent_id` na própria tabela). Nenhuma tabela nova. O tipo (`kind`) de uma subcategoria é sempre derivado do pai — sincronizado no model (criação/edição da própria subcategoria) e propagado explicitamente pelo controller quando o pai muda de tipo (side effect, não callback, por `principles.md`).

```mermaid
erDiagram
  CATEGORY ||--o{ CATEGORY : "subcategories (parent_id)"
  CATEGORY ||--o{ CATEGORY_RULE : has
  CATEGORY ||--o{ TRANSACTION : categorizes
```

```mermaid
flowchart TD
  A[POST/PATCH categories] --> B{parent_id presente?}
  B -- não --> C[top-level, kind do form]
  B -- sim --> D[Current.user.categories.find parent_id]
  D -->|404 se não existe/outro usuário| X[404]
  D --> E[before_validation: kind = parent.kind]
  E --> F{parent.parent_id presente?}
  F -- sim --> G[422: mãe não pode ser subcategoria]
  F -- não --> H{subcategories.exists?}
  H -- sim --> I[422: já tem subcategorias]
  H -- não --> J[salva]
  J --> K{kind mudou nesta request?}
  K -- sim --> L[subcategories.update_all kind: novo kind]
  K -- não --> M[fim]
```

```mermaid
flowchart LR
  R[category_rows] --> S[categorias com gasto direto != 0]
  S --> T[+ pais sem gasto direto cujo filho tem gasto: stub, spent_cents = nil]
  T --> U[agrupa: top-level primeiro, cada um seguido das próprias subcategorias]
```

## Code Reuse Analysis

- `visibility_controller.js` (já existe, de Formatos) — reusado no form de categoria para esconder o campo `kind` quando uma categoria-mãe é escolhida. Ajuste necessário: a condição de toggle usava `if (showValue)`, que trata `data-visibility-show-value=""` (string vazia, meu caso — "mostra só quando o select está em branco") como ausente. Trocada para `if (showValue !== undefined)`, que distingue atributo ausente (grupo sempre visível, comportamento de Formatos inalterado) de atributo presente e vazio (grupo participa do toggle). **Já aplicado nesta sessão**, antes de escrever este design.
- `field_tag` / `table_tag` / `pagination_tag` / `link_button_tag` / `action_button_tag` — reusados sem alteração nas views de categorias.
- `Category.kind_options` / `kind_label` — reusados sem alteração.
- Padrão de scoping cross-user (`Current.user.categories.find(...)` → 404 automático via `ActiveRecord::RecordNotFound`) — já usado em `AccountsController` para `import_format_id`; mesmo padrão aplicado a `parent_id`.
- `.page(params[:page])` do Kaminari — mantido no index de categorias, mas paginando grupos de topo (ver Tech Decisions).

## Components

### `Category` (model)
- **Purpose:** hierarquia de 1 nível, herança/cascade de `kind`, helpers de exibição/agrupamento.
- **Location:** `app/models/category.rb`
- **Interfaces:**
  - `belongs_to :parent, class_name: "Category", optional: true`
  - `has_many :subcategories, class_name: "Category", foreign_key: :parent_id, dependent: :destroy, inverse_of: :parent`
  - `scope :top_level, -> { where(parent_id: nil) }`
  - `.grouped_for(user) : Array<Category>` — top-level ordenados (`.ordered`) intercalados com as próprias subcategorias (`.ordered`) logo em seguida, para popular selects.
  - `.parent_options_for(user, excluding:) : Array<[name, id]>` — top-level do usuário, exclui o próprio registro (via `where.not(id: excluding.id)`, no-op para registro novo).
  - `#subcategory? : Boolean` — `parent_id.present?`
  - `#select_label : String` — `"— #{name}"` se subcategoria, senão `name`.
- **Dependencies:** nenhuma nova.
- **Reuses:** `KINDS`, `.ordered`, `normalizes :name`.

Validações/callback novos:
- `before_validation :inherit_kind_from_parent, if: -> { parent_id.present? }` — `self.kind = parent.kind`.
- `validate :parent_is_top_level` — erro em `parent_id`, mensagem "não pode ser uma subcategoria", quando `parent&.parent_id.present?`.
- `validate :parent_is_not_self` — erro em `parent_id`, mensagem "não pode ser a própria categoria", quando `parent_id == id`.
- `validate :cannot_become_subcategory_with_children` — erro em `parent_id`, mensagem "não pode virar subcategoria porque já tem subcategorias", quando `subcategories.exists?`.

Nenhuma validação de propriedade cross-user no model — resolvido no controller via `Current.user.categories.find`, consistente com AD-005.

### `CategoriesController`
- **Purpose:** aceitar `parent_id` em create/update, resolver e cascatear kind.
- **Location:** `app/controllers/categories_controller.rb`
- **Interfaces:** `category_params` passa a incluir `:parent_id`; `create`/`update` resolvem `parent_id` via `Current.user.categories.find` (404 se ausente/outro usuário) antes de atribuir `@category.parent`; `update` roda `@category.subcategories.update_all(kind: @category.kind) if @category.saved_change_to_kind?` após salvar com sucesso; `index` passa a usar `Current.user.categories.top_level.ordered.includes(:subcategories).page(params[:page])`.
- **Dependencies:** `Category`.
- **Reuses:** padrão idêntico ao de `import_format_id` em `AccountsController`.

### `CategoryRemoval` (service)
- **Purpose:** apagar categoria e cascatear para subcategorias.
- **Location:** `app/services/category_removal.rb`
- **Interfaces:** `#remove` — dentro de uma transação, para cada subcategoria (se houver) zera `category_id`/`category_source` das transações dela e destrói; depois faz o mesmo para a própria categoria.
- **Dependencies:** `Category#subcategories`, `Transaction`.
- **Reuses:** a própria lógica atual de nullify+destroy, extraída para um método privado reutilizado nos dois passos.

### `Category.grouped_for` — consumido em 3 pontos
- `category_rules_controller.rb` (`create`, `edit`, `update`): `@categories = Category.grouped_for(Current.user)` (troca de `Current.user.categories.ordered`).
- `transactions_controller.rb` (`index`, `update`): idem.
- Views `category_rules/_form.html.erb` e `transactions/_transaction.html.erb`: trocam `category.name` por `category.select_label` no `.map` que monta as choices do select.

### `categories/_form.html.erb`
- **Purpose:** campo de categoria-mãe + esconder `kind` quando uma mãe é escolhida.
- **Location:** `app/views/categories/_form.html.erb`
- **Interfaces:** `form_with ..., data: { controller: "visibility" }`; select de `parent_id` com `choices: Category.parent_options_for(Current.user, excluding: category)`, `data: { visibility_target: "select", action: "visibility#update" }`, `include_blank` (padrão do `field_tag`); campo `kind` envolvido em `<div data-visibility-target="group" data-visibility-show-value="">`.
- **Reuses:** `field_tag`, `visibility_controller`.

### `categories/index.html.erb`
- **Purpose:** listagem indentada, paginação por grupo de topo.
- **Location:** `app/views/categories/index.html.erb`
- **Interfaces:** para cada categoria top-level da página, renderiza a linha da mãe e, em seguida, uma linha por subcategoria (via `category.subcategories.ordered`, já carregado por `includes`), com classe de indentação (`pl-8`) e `select_label` ("— nome") na coluna Nome.
- **Reuses:** `table_tag`, `pagination_tag`, `link_button_tag`, `action_button_tag`.

Novo helper `category_delete_confirm(category)` em `ApplicationHelper`: retorna o texto de confirmação com aviso de cascata quando `category.subcategories.any?`, senão o texto atual inalterado. Usado nas duas linhas (mãe e subcategoria — para subcategoria, `subcategories` é sempre vazio por construção, cai no texto simples automaticamente).

### `MonthlyReport` / `ReportHistory` (services)
- **Purpose:** listar subcategorias como linha própria, indentada sob a mãe, sem somar no valor da mãe; sintetizar linha "stub" (sem valor, sem link) quando a mãe não tem gasto direto mas uma subcategoria tem.
- **Location:** `app/services/monthly_report.rb`, `app/services/report_history.rb`
- **Interfaces (mudança apenas em `category_rows`):**
  1. Parte da mesma consulta de gasto por `category_id` de hoje (já filtra valores zerados).
  2. Busca as categorias com gasto direto (`ids`).
  3. Calcula `stub_parent_ids = parent_ids dessas categorias que não estão em ids` e busca essas categorias também.
  4. Agrupa: top-level primeiro (mantendo o critério de ordenação já existente em cada serviço — `MonthlyReport` por gasto descendente, `ReportHistory` por nome), cada um imediatamente seguido das próprias subcategorias com gasto (mesmo critério de ordenação dos irmãos).
  5. Para `MonthlyReport`, o valor de uma linha "stub" (mãe sem gasto direto) é representado como ausência de valor, não zero — a `Row` existente carrega `spent_cents: nil` nesse caso (distinto de um valor real, que nunca é zero já que a query de origem filtra zeros).
  6. `ReportHistory` **não precisa mudar** `cell_cents`/`total_cents`: ambos já operam sobre o hash bruto `[category_id, month] => cents`, então uma célula de uma categoria sem gasto naquele mês já retorna `nil` (branco) automaticamente — só `category_rows` muda (quais categorias aparecem e em que ordem).
- **Dependencies:** `Category` (para `parent_id`, `select_label`, `subcategory?`).
- **Reuses:** estrutura `Row`/hash de gasto já existente; nenhuma mudança de schema/índice necessária.

### Views de relatório (`reports/show.html.erb`, `reports/index.html.erb`)
- Coluna Nome usa `category.select_label` em vez de `category.name` (prefixo "— " para subcategoria) e recebe `pl-8` quando `category&.subcategory?`.
- `reports/show.html.erb`: linha "stub" (parent sem gasto direto, `row.spent_cents.nil?`) renderiza o nome sem link e sem valor (célula em branco), em vez de `money(0)`.
- `reports/index.html.erb`: nenhuma mudança de lógica de célula — `cell_cents` já retorna `nil` para uma categoria sem gasto naquele mês, e a view já trata isso como célula em branco hoje.

## Data Models

Migration nova (uma), sem backfill — sistema ainda não está em produção (mesma justificativa usada em `import_formats`):

```ruby
class AddParentToCategories < ActiveRecord::Migration[8.1]
  def change
    add_reference :categories, :parent, foreign_key: { to_table: :categories }, null: true
  end
end
```

Sem índice extra além do que `add_reference` já cria (`index_categories_on_parent_id`) — volume de categorias por usuário é pequeno (dezenas, não milhares), não há necessidade de índice composto.

## Error Handling Strategy

| Condição | Camada | Resultado |
|---|---|---|
| `parent_id` em branco | Controller | não atribui `parent`, segue fluxo top-level de hoje |
| `parent_id` de categoria inexistente ou de outro usuário | Controller (`Current.user.categories.find`) | 404, sem tocar no registro |
| `parent_id` aponta para uma subcategoria | Model (`parent_is_top_level`) | 422 em `parent_id`, "não pode ser uma subcategoria" |
| `parent_id == id` (self-reference, só em update) | Model (`parent_is_not_self`) | 422 em `parent_id`, "não pode ser a própria categoria" |
| Categoria com subcategorias tenta ganhar `parent_id` | Model (`cannot_become_subcategory_with_children`) | 422 em `parent_id`, "não pode virar subcategoria porque já tem subcategorias" |
| `kind` submetido no formulário quando há `parent_id` | Model (`before_validation`) | ignorado silenciosamente, sobrescrito pelo kind do pai |
| Apagar categoria com subcategorias | Service (`CategoryRemoval`) | cascade: nullifica transações de cada subcategoria e da própria, destrói ambas, tudo em uma transação |
| Apagar subcategoria isolada | Service (`CategoryRemoval`) | comportamento de hoje, inalterado |

## Risks & Concerns

| Risco | Mitigação |
|---|---|
| Cascade de `kind` do pai para os filhos rodando como callback violaria `principles.md` (side effects em services, não callbacks) | Implementado como código explícito no controller (`update_all` após save bem-sucedido), não como `after_update` no model |
| `MonthlyReport`/`ReportHistory` têm critérios de ordenação diferentes hoje (gasto desc. vs. nome) — juntar hierarquia sem uniformizar isso é fácil de errar | Design mantém explicitamente o critério de ordenação de cada serviço, só aplicado também às subcategorias dentro do grupo do próprio pai |
| Linha "stub" sendo confundida com uma linha de gasto real zero | `spent_cents` usa `nil` (não `0`) para stub — view distingue por `nil?`, nunca renderiza `money(0)` numa stub |
| `update_all` no cascade de kind pula callbacks/validations dos filhos | Aceitável aqui: só copia um valor já validado (`kind` do pai, que acabou de passar pela própria validação); não há outro campo sendo tocado |
| Reusar `visibility_controller` com show-value vazio quebrar o uso existente em Formatos | Checada a condição: grupos de Formatos nunca usam `data-visibility-show-value=""`, só valores não-vazios (`"csv"`/`"pdf"`) ou omitem o atributo — mudança de `if (showValue)` para `if (showValue !== undefined)` não altera nenhum comportamento existente |

## Tech Decisions

| Decisão | Alternativa considerada | Motivo |
|---|---|---|
| Cascade de kind via `update_all` explícito no controller, não callback | `after_update :cascade_kind_to_subcategories` no model | `principles.md`: side effects (mudar outros registros) pertencem a services/controllers, não a callbacks de model |
| Scoping de `parent_id` cross-user via `Current.user.categories.find` (404) no controller, não validação de model | Validação de model checando `parent.user_id == user_id` | Consistente com AD-005 e o padrão já usado para `import_format_id` em `AccountsController` |
| `Category.grouped_for`/`select_label`/`parent_options_for` como métodos de classe/instância no model | Duplicar a lógica de agrupamento nos 3 controllers que montam selects | DRY de conhecimento (regra de exibição hierárquica é uma coisa só, usada em 3 lugares) |
| Linha "stub" representada com `spent_cents: nil` em vez de criar um segundo tipo de Row/flag booleano | Adicionar campo `stub: true/false` à `Row` | `nil` já é semanticamente "sem dado" no domínio (mesmo padrão que `cell_cents`/`total_cents` já usam hoje para "sem gasto no mês") — menos uma distinção nova pra manter |
| Paginação do index de categorias por grupo de topo (nunca separa mãe das próprias subcategorias entre páginas) | Paginar linhas soltas (mãe e subcategoria contam como 1 cada pro limite de 20) | Fiel ao SUB-13 (AC3 da spec): uma subcategoria nunca aparece "órfã" numa página sem a mãe |
