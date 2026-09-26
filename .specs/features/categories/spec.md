# Categories Specification

Fonte: `.design/controle-de-gastos.md` › Category. Slice 3 de 6. Depende de: authentication.

## Problem Statement

A pergunta que o app responde é "quanto gastei na categoria X no mês Y". Cada categoria tem um tipo (`expense`, `transfer`, `income`) que decide se entra no relatório (Key decision 5). O usuário começa com uma lista padrão e regras padrão que já tiram pagamento de fatura do relatório, para não contar o mesmo gasto duas vezes.

## Goals

- [ ] Usuário recém-cadastrado já tem 13 categorias e 4 regras, sem configurar nada.
- [ ] Apagar uma categoria nunca faz transações sumirem do total: elas voltam para "Sem categoria".

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Orçamento ou limite por categoria | não é a pergunta que Daniel quer responder |
| Subcategorias / hierarquia | não pedido |
| CRUD de `CategoryRule` pela interface | slice categorization |
| Categorização por IA | fora dos conceitos do curso e do prazo |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Lista padrão de categorias | `expense`: Mercado, Alimentação fora, Transporte, Moradia, Saúde, Assinaturas, Compras, Lazer, Educação, Pets, Outros; `transfer`: Transferência; `income`: Receita | default registrado no design (open item 1) | n |
| Regras padrão | 4 `CategoryRule` para Transferência: "Pagamento de fatura", "Pagamento em ", "Pagamentos Validos Normais", "Pagamento de boleto efetuado - BANCO XP" (o espaço final de "Pagamento em " faz parte do padrão) | default registrado no design (open item 2), lido nas amostras | n |
| Onde nasce a tabela `category_rules` | migration e model `CategoryRule` (colunas do design: `user_id`, `category_id`, `pattern`) nascem nesta slice; a interface de regras fica em categorization | as regras padrão precisam da tabela antes da slice categorization | n |
| Unicidade do nome | sem diferenciar maiúsculas, após `strip`, por usuário | igual a accounts | n |
| `kind` editável | sim; mudar `kind` muda relatórios passados imediatamente | categoria é classificação, não dado importado; reverter é editar de novo | n |
| Ordem da lista | agrupada por `kind` (expense, transfer, income), depois por nome | leitura rápida do que entra no relatório | n |
| Confirmação antes de apagar | `data-turbo-confirm` com "Apagar a categoria <nome>? As transações dela voltam para Sem categoria." | apagar descategoriza transações | n |
| Status do redirect depois de apagar | 303 `see_other`, não 302 | redirect depois de `DELETE` precisa de 303 para o navegador/Turbo seguir com `GET`; mesmo critério de AUTH-08 e ACCT-10; corrigido no Execute do T7 | n |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Categorias e regras padrão no cadastro ⭐ MVP

**User Story**: Como usuário novo, quero começar com categorias e regras prontas para importar e já ver pagamento de fatura fora do relatório.

**Why P1**: sem categorias não há relatório; sem as regras padrão o primeiro relatório conta a fatura duas vezes.

**Acceptance Criteria**:

1. WHEN um `User` é cadastrado THEN o sistema SHALL criar para ele as 13 categorias da lista padrão com os `kind` indicados.
2. WHEN um `User` é cadastrado THEN o sistema SHALL criar para ele as 4 `CategoryRule` padrão, todas apontando para a categoria Transferência dele.
3. IF a criação de alguma categoria ou regra padrão falha THEN o sistema SHALL não gravar o `User`, nenhuma categoria e nenhuma regra (mesma transação de banco).
4. The system SHALL criar as categorias padrão de um usuário sem afetar as de outro usuário.

**Independent Test**: cadastrar um usuário e ver as 13 categorias em `/categories`.

---

### P1: Gerenciar categorias ⭐ MVP

**User Story**: Como usuário, quero criar, renomear, mudar o tipo e apagar categorias para que o relatório use os meus nomes.

**Why P1**: a lista padrão não cobre todo gasto; editar é a saída para "Outros" inflado.

**Acceptance Criteria**:

1. WHEN o usuário envia `POST /categories` com `name` não vazio e `kind` em `expense`, `transfer` ou `income` THEN o sistema SHALL gravar a `Category` e redirecionar (302) para `/categories`.
2. IF o `name` já existe em outra `Category` do mesmo usuário (sem diferenciar maiúsculas) THEN o sistema SHALL responder 422 com erro no campo nome e SHALL não gravar.
3. IF `name` está vazio ou `kind` está fora do enum THEN o sistema SHALL responder 422 com erro no campo e SHALL não gravar.
4. WHEN o usuário envia `PATCH /categories/:id` com `name` e `kind` válidos THEN o sistema SHALL gravar os dois e redirecionar (302) para `/categories`.
5. WHEN o usuário apaga uma `Category` que tem transações THEN o sistema SHALL gravar `category_id` e `category_source` nulos nessas transações.
6. WHEN o usuário apaga uma `Category` THEN o sistema SHALL apagar as `CategoryRule` que apontam para ela e redirecionar (303) para `/categories`.
7. IF `:id` pertence a outro usuário em `edit`, `update` ou `destroy` THEN o sistema SHALL responder 404 e SHALL não alterar nada.
8. The system SHALL listar em `/categories` só as categorias do usuário da sessão, agrupadas por `kind` e ordenadas por nome.

**Independent Test**: criar "Farmácia" (expense), renomear para "Remédios", apagar e ver sumir da lista.

---

## Edge Cases

- IF o usuário apaga a categoria Transferência THEN o sistema SHALL apagar as 4 regras padrão junto (AC 6), sem tratamento especial.
- WHEN AC 5 roda sobre uma `Category` sem transações THEN o sistema SHALL apagar a categoria normalmente.

## Implicit-Requirement Sweep

- Input validation: gerenciar AC 2-3.
- Failure / partial failure: padrão AC 3 (tudo ou nada no cadastro).
- Auth boundaries: gerenciar AC 7-8, padrão AC 4.
- Data lifecycle: gerenciar AC 5-6 (apagar descategoriza, apaga regras).
- Remaining dimensions N/A for this scope - CRUD síncrono de um usuário, sem chamada externa nem máquina de estados. AC 5 só é verificável de ponta a ponta quando a slice imports criar `transactions`; até lá o teste usa a associação declarada na slice imports.

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| CAT-01 | P1: Padrão no cadastro - AC 1 | T3, T4 | Implementing |
| CAT-02 | P1: Padrão no cadastro - AC 2 | T3, T4 | Implementing |
| CAT-03 | P1: Padrão no cadastro - AC 3 | T4 | Implementing |
| CAT-04 | P1: Padrão no cadastro - AC 4 | T3 | Implementing |
| CAT-05 | P1: Gerenciar - AC 1 | T5 | Implementing |
| CAT-06 | P1: Gerenciar - AC 2 | T1, T5 | Implementing |
| CAT-07 | P1: Gerenciar - AC 3 | T1, T5 | Implementing |
| CAT-08 | P1: Gerenciar - AC 4 | T6 | Implementing |
| CAT-09 | P1: Gerenciar - AC 5 | slice imports (adiado) | In Tasks |
| CAT-10 | P1: Gerenciar - AC 6 | T2, T7 | Implementing |
| CAT-11 | P1: Gerenciar - AC 7 | T6, T7 | Implementing |
| CAT-12 | P1: Gerenciar - AC 8 | T1, T5 | Implementing |

**Coverage:** 12 total, 11 mapped to tasks, 1 adiado para a slice imports (CAT-09)

---

## Success Criteria

- [ ] Cadastro cria 13 categorias e 4 regras em uma transação.
- [ ] Nenhuma transação desaparece do total do relatório ao apagar uma categoria.
