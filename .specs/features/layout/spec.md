# Layout Specification

Fonte: pedido de Daniel em 2026-09-25 (AD-010). Slice extra, executada entre accounts e categories. Depende de: authentication, accounts.

## Problem Statement

As telas de authentication e accounts usam HTML puro, sem estilo. O app é o projeto de conclusão do curso e vai ser apresentado a avaliadores. Um visual cru prejudica a leitura das tabelas de relatório e a navegação entre as seções. Fazer o layout agora faz as 4 slices seguintes já nascerem com o visual final, sem retrabalho nas views perto do prazo (2026-10-23).

## Goals

- [ ] Toda tela existente usa o layout base com Tailwind e os mesmos componentes de formulário, botão, tabela e aviso.
- [ ] As slices categories, imports, categorization e reports montam telas novas só com os componentes desta slice, sem CSS novo.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Modo escuro | não pedido; dobra o trabalho de cores |
| daisyUI ou outra biblioteca de componentes | Daniel escolheu Tailwind puro com helper + partial (AD-010) |
| Links de navegação para Importações, Transações e Relatório | as rotas ainda não existem; cada slice acrescenta o seu link |
| Logo, ícones e identidade visual própria | não pedido; o nome do app em texto basta |
| Gráficos | já adiado para depois da entrega (design, open item 1) |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Momento | agora, antes de categories | resposta de Daniel em 2026-09-25 | y |
| Ferramenta | Tailwind puro via `tailwindcss-rails` (sem Node), com componentes como helper `*_tag` + partial em `app/views/components/` | resposta de Daniel; convenção do `rails-dev` (`view.md`) | y |
| Aparência (cores, espaçamento, tipografia) | paleta neutra (cinza) com uma cor de destaque para ação primária; fonte do sistema; largura máxima de conteúdo | nada no design doc; neutro e legível para tabelas de dinheiro | y |
| Como a aparência é verificada | pela UAT visual no navegador (`claude-in-chrome`, com capturas de tela em 1280px e 375px), não por teste automatizado | estilo não tem um resultado binário que o request spec consiga afirmar; os testes cobrem estrutura e acessibilidade | y |
| Telas de visitante (login, cadastro, senha) | cartão centralizado, sem barra de navegação | só há uma ação por tela | y |
| Textos existentes | não mudam; testes de authentication e accounts continuam passando sem alteração de texto | layout não é mudança de comportamento | y |
| Nome do app na barra | "Controle de Gastos" | nome do design doc; hoje o `<title>` diz "Financial Control" | y |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Layout base com navegação ⭐ MVP

**User Story**: Como usuário, quero uma barra de navegação e avisos visíveis em toda página, para saber onde estou e o que aconteceu depois de cada ação.

**Why P1**: todas as telas das próximas slices dependem do layout base.

**Acceptance Criteria**:

1. The system SHALL carregar em toda página HTML a folha de estilo compilada do Tailwind.
2. WHILE o usuário tem sessão, the system SHALL mostrar no topo de toda página um `nav` com "Controle de Gastos" linkando para `/`, o link "Contas" para `/accounts` e o botão "Sair".
3. WHILE o visitante não tem sessão, the system SHALL não mostrar o `nav` de navegação.
4. WHEN a página atual pertence à seção de um link do `nav` THEN o sistema SHALL marcar esse link com `aria-current="page"`.
5. WHEN há `flash[:notice]` THEN o sistema SHALL mostrá-lo num elemento com `role="status"`.
6. WHEN há `flash[:alert]` THEN o sistema SHALL mostrá-lo num elemento com `role="alert"`.
7. The system SHALL usar "Controle de Gastos" como título padrão da página e como sufixo do título das telas com título próprio (ex.: "Contas · Controle de Gastos").

**Independent Test**: logar, abrir `/accounts`, ver o `nav` com "Contas" marcado como atual; criar uma conta e ver o aviso com `role="status"`.

---

### P1: Componentes de formulário acessíveis ⭐ MVP

**User Story**: Como usuário, quero formulários com rótulos e erros claros, para corrigir o que está errado sem adivinhar.

**Why P1**: login, cadastro, contas e as slices seguintes são formulários.

**Acceptance Criteria**:

1. The system SHALL ligar todo campo de formulário a um `label` com `for` igual ao `id` do campo.
2. IF um campo tem erro de validação THEN o sistema SHALL marcar o campo com `aria-invalid="true"` e ligá-lo à mensagem de erro por `aria-describedby`.
3. The system SHALL manter o `id` `<atributo>_error` na mensagem de erro de cada campo.
4. The system SHALL montar os formulários de login, cadastro, esqueci a senha, nova senha, nova conta e editar conta com o mesmo componente de campo (rótulo + campo + erro), identificado no HTML por `data-component="field"`.

**Independent Test**: enviar o cadastro com e-mail repetido e ver o campo e-mail com `aria-invalid="true"` apontando para `#email_address_error`.

---

### P1: Telas existentes com o visual novo ⭐ MVP

**User Story**: Como avaliador do curso, quero ver telas limpas e consistentes, para avaliar o app sem me distrair com HTML cru.

**Why P1**: é o objetivo do pedido.

**Acceptance Criteria**:

1. The system SHALL renderizar as telas de visitante (login, cadastro, esqueci a senha, nova senha) dentro do componente de cartão centralizado.
2. The system SHALL renderizar a lista de contas com o componente de tabela e as ações "Editar" e "Apagar" com o componente de botão.
3. WHILE o usuário não tem contas, the system SHALL mostrar o componente de estado vazio com o texto "Nenhuma conta cadastrada" e o botão "Nova conta".
4. The system SHALL mostrar toda tela sem rolagem horizontal numa janela de 375px de largura.

**Independent Test**: abrir cada tela em 1280px e em 375px e comparar com as capturas da UAT.

---

## Edge Cases

- WHEN o campo tem mais de um erro THEN o sistema SHALL mostrar todos na mesma mensagem ligada por `aria-describedby`.
- WHEN o nome da conta é longo (60+ caracteres) THEN o sistema SHALL quebrar a linha na tabela sem rolagem horizontal em 375px.

## Implicit-Requirement Sweep

- Input validation: formulários AC 2-3 (apresentação do erro; a validação em si já existe).
- Remaining dimensions N/A for this scope: é apresentação sobre telas que já existem, sem dado novo, sem chamada externa e sem estado.

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| LAY-01 | P1: Layout base - AC 1 | T1 | Implementing |
| LAY-02 | P1: Layout base - AC 2 | T4 | Implementing |
| LAY-03 | P1: Layout base - AC 3 | T4 | Implementing |
| LAY-04 | P1: Layout base - AC 4 | T4 | Implementing |
| LAY-05 | P1: Layout base - AC 5 | T4 | Implementing |
| LAY-06 | P1: Layout base - AC 6 | T4 | Implementing |
| LAY-07 | P1: Layout base - AC 7 | T4 | Implementing |
| LAY-08 | P1: Formulários - AC 1 | T2, T5, T6 | Implementing |
| LAY-09 | P1: Formulários - AC 2 | T2, T5 | Implementing |
| LAY-10 | P1: Formulários - AC 3 | T2 | Implementing |
| LAY-11 | P1: Formulários - AC 4 | T5, T6 | Implementing |
| LAY-12 | P1: Telas existentes - AC 1 | T3, T5, UAT | Implementing |
| LAY-13 | P1: Telas existentes - AC 2 | T3, T6, UAT | Implementing |
| LAY-14 | P1: Telas existentes - AC 3 | T3, T6 | Implementing |
| LAY-15 | P1: Telas existentes - AC 4 | UAT | In Tasks |
| LAY-16 | Edge Cases - vários erros no campo | T2 | Implementing |
| LAY-17 | Edge Cases - nome de conta longo | T3, T6, UAT | Implementing |

**Coverage:** 17 total, 17 mapped to tasks (LAY-15 só pela UAT visual), 0 unmapped

---

## Success Criteria

- [ ] UAT visual aprovada por Daniel nas 7 telas, em 1280px e 375px.
- [ ] Nenhum teste de authentication ou accounts muda de texto esperado.
