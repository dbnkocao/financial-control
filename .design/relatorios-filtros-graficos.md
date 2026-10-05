# Relatórios com filtros e gráficos

> Plan from this document. Each slice below carries its own shape - copy it, do not re-derive it.
> Status: confirmed by Daniel, 2026-10-04

## Situation

- Project: em construção ativa. Pós em Rails, entrega em 2026-10-23. Os relatórios mensal (`/reports/:month`) e histórico (`/reports`) já existem, só com tabela.
- Decision: decidido por Daniel em 2026-10-04. Ele antecipa o gráfico que `.design/controle-de-gastos.md` (slice Report, default 1) tinha deixado para depois da entrega.
- In flight: o filtro de categoria segue o precedente de `/transactions` (mãe inclui subcategorias, opção "Sem categoria"). A mudança não commitada em formatos de importação, sidebar e componentes fica fora.
- At stake: baixo. A mudança só lê dados, sem migração, e se reverte numa tarde. O custo real é o prazo de 19 dias.

## Problem

O histórico mostra 12 meses × categoria em números. Duas perguntas que Daniel quer responder não saem dele sem fazer conta de cabeça:

- **Evolução:** como a categoria X variou no tempo. Hoje é preciso comparar números ao longo de uma linha.
- **Composição:** para onde foi o dinheiro num período de vários meses. Hoje só existe o total por categoria de 1 mês por vez (`/reports/:month`). Para jul–set, é preciso somar 3 páginas à mão.

A tabela também não deixa isolar categorias nem escolher o período: são sempre os 12 meses mais recentes com dado, com todas as categorias. Não há medição. O substituto declarado é somar à mão ou abrir `/transactions` filtrado e ler linha a linha. Por que agora: a banca é a última chance de demonstrar a feature, e depois dela o projeto deixa de ter prazo.

## Success

- Worked if: Daniel responde "quanto gastei em X de jul a set" e "X subiu ou caiu nos últimos 6 meses" só em `/reports`, sem somar à mão nem abrir `/transactions`.
- Going wrong: o total do gráfico diverge do total da tabela para o mesmo filtro; ou o filtro some ao alternar tabela/gráfico.
- Review: banca, 2026-10-23 - Daniel.

## Boundary

In: período por intervalo de meses de referência, filtro por várias categorias, alternância tabela/gráfico em `/reports`, gráfico de composição e gráfico de evolução.

Out:
- Filtro por data exata (dia): quebraria a Key decision 2 de `controle-de-gastos.md` (relatórios agrupam por mês de referência).
- Filtro por conta: não foi pedido.
- Exportar (CSV/PDF): não foi pedido.
- Gráfico em `/reports/:month`: o `/reports` com período de 1 mês já responde isso.
- Receita e transferência: continuam fora (Key decision 5 de `controle-de-gastos.md`).

Unchanged: `/reports/:month`, `MonthlyReport`, `GET /` (redireciona para o mês), `/transactions` e os links de célula para `/transactions?month=&category_id=`.

## Shape

O registro continua sendo `Transaction` somada por categoria `expense` e mês de referência. Não há tabela nova. A operação é `GET /reports` com período, categorias e modo de visão na query string. `ReportHistory` passa a receber esse filtro e entrega a mesma soma em duas formas: a tabela hierárquica e as séries do gráfico, com subcategorias somadas na mãe. O gráfico é desenhado no navegador por uma biblioteca de gráficos vendorizada pelo importmap, ligada por um controller Stimulus que lê os dados embutidos no HTML pelo servidor. Não há endpoint JSON nem build Node, o que respeita o AD-010. A porta é pequena: trocar a biblioteca mexe num controller e num pin.

Alternativa mais pesada: um gem de gráficos com helpers Ruby (ex.: Chartkick + groupdate). Ela só compensa com vários gráficos espalhados pelo app, e aqui é uma página com dois. Outra alternativa: barras em CSS/SVG desenhadas no servidor, sem JS. Ela perde porque o tooltip com o detalhe das subcategorias e as barras empilhadas por mês viram código de desenho próprio.

## Key decisions

1. **O período é um intervalo fechado de meses de referência (`from`..`to`, `aaaa-mm`), e todo mês do intervalo aparece, mesmo sem gasto (mostra vazio na tabela e zero no gráfico).** Isso muda o histórico atual, que lista só os meses com dado. Sem parâmetros, `to` é o mês dado por `MonthlyReport.initial_month_for` e `from` fica 11 meses antes. O intervalo tem no máximo 24 meses.
2. **O filtro de categorias aceita várias categorias `expense`. Escolher uma mãe inclui as subcategorias dela. "Sem categoria" é uma opção selecionável.** Sem seleção, o relatório traz todas as `expense` mais "Sem categoria", como hoje. Com seleção, só entra o que foi escolhido, e os totais somam só isso.
3. **O filtro e o modo de visão vivem só na URL, e parâmetro inválido é ignorado em silêncio.** O link para um relatório filtrado reproduz a mesma tela, e nada é guardado na sessão. Mês malformado, categoria de outro usuário ou `view` desconhecida caem no default, nunca em 4xx. Se `from` vier depois de `to`, os dois trocam de lugar.
4. **Tabela e gráfico vêm da mesma soma, e o total é idêntico nos dois.** No gráfico, cada barra ou segmento é uma categoria de topo com as subcategorias somadas. O tooltip detalha a soma por subcategoria quando existe alguma. A tabela mantém mãe e subcategorias indentadas.
5. **Os dados do gráfico vão no HTML renderizado pelo servidor. O navegador só desenha.** Toda regra de soma, filtro e agrupamento fica no Ruby e é testada em spec de service e de request. O JS não calcula nada.

## Work

| Slice | Delivers | Status |
|---|---|---|
| [Report filter](#report-filter) | `/reports` com período e categorias, tabela filtrada | open — 2 defaults taken |
| [Report chart](#report-chart) | alternância tabela/gráfico, composição e evolução com tooltip por subcategoria | open — 2 defaults taken |

Order: Report filter → Report chart.

Already handled by existing code: clique numa célula → `/transactions?month=&category_id=` (já existe e continua igual).

Derivable from the repository, left to the plan: textos em português, `R$ 1.234,56`, `mm/aaaa`. O formulário de filtro é GET, com o mesmo layout e componentes do filtro de `/transactions`. O estado vazio usa `empty_state_tag`, como hoje. Cores do gráfico seguem a skill `dataviz`.

### Report filter

**Delivers** `/reports` filtrado por período e categorias (Key decisions 1–3), com a tabela atual somando só o filtro. **Status: open.**

| State | What should happen | Caller sees |
|---|---|---|
| Sem parâmetros | período default (Key decision 1), todas as categorias | tabela de 12 meses consecutivos |
| Período escolhido | colunas = todos os meses de `from` a `to` | tabela, com coluna vazia em mês sem gasto |
| `from` > `to` | os dois trocam de lugar | tabela do intervalo invertido |
| Intervalo > 24 meses | `from` vira `to` − 23 meses | tabela de 24 meses e o período ajustado no formulário |
| Mês malformado | o parâmetro é ignorado e vale o default | 200 com o default |
| Categorias escolhidas | só elas e as subcategorias delas; total = soma delas | tabela filtrada, seleção mantida no formulário |
| "Sem categoria" escolhida | linha "Sem categoria" entra | idem |
| Categoria de outro usuário ou inexistente | id ignorado | 200, como se não viesse |
| Nenhuma transação importada | nada a somar | estado vazio atual com link para `/imports/new` |
| Período ou filtro sem gasto | nada a somar | estado vazio "Nenhum gasto no período" com link para limpar o filtro |

`GET /reports` `?from=aaaa-mm&to=aaaa-mm&category_ids[]=<id>|none&view=table|chart` → `200` HTML

Alternatives considered: continuar listando só os meses com dado. Ganha se o intervalo tiver muitos meses vazios. Com período escolhido pelo usuário e com o gráfico de evolução, o buraco precisa aparecer.

1. Limite do intervalo - default 24 meses (a tabela continua legível com rolagem horizontal).
2. Opções do filtro de categoria - default: só categorias `expense` e "Sem categoria", agrupadas mãe → subcategorias, como no seletor de `/transactions`.

### Report chart

**Delivers** a alternância tabela/gráfico em `/reports` e dois gráficos sobre o mesmo filtro (Key decisions 4–5). **Status: open.**

| State | What should happen | Caller sees |
|---|---|---|
| `view` ausente ou inválido | modo tabela | tabela |
| `view=chart` | modo gráfico, sem tabela | gráfico de composição e gráfico de evolução |
| Alternar o modo | filtro mantido; só `view` muda | mesma URL com outro `view` |
| Aplicar filtro no modo gráfico | modo mantido | gráficos com o filtro novo |
| Composição | uma barra horizontal por categoria de topo (e "Sem categoria"), com o total do período, em ordem decrescente | barras |
| Evolução | uma barra por mês do período, empilhada por categoria de topo | barras empilhadas |
| Passar o mouse numa barra ou segmento de mãe com subcategorias | detalha valor da mãe direta e de cada subcategoria | tooltip com a quebra |
| Mãe sem subcategorias com gasto | só o valor | tooltip simples |
| Período sem gasto | igual ao modo tabela | estado vazio, sem gráfico |
| JS indisponível | nenhum desenho | os dados continuam acessíveis no modo tabela |

Nenhum endpoint novo: os dados vão no HTML de `GET /reports?view=chart` (Key decision 5).

Alternatives considered: linhas em vez de barras empilhadas na evolução. Ganha com poucas categorias selecionadas e período longo, mas com todas as categorias vira emaranhado. Fica para trocar no próprio controller se Daniel preferir ao ver.

1. Modo padrão - default `table` (comportamento atual, e os links de célula ficam no modo tabela).
2. Biblioteca - default Chart.js vendorizada com `bin/importmap pin`. Ela tem barra horizontal, barra empilhada e callback de tooltip nativos, e funciona sem Node. A confirmação é que o pin resolve as dependências dela no importmap. Se não resolver, troca-se por outra biblioteca ESM sem mudar nada acima do controller.

## Sources

- `.design/controle-de-gastos.md` - Key decisions 2 e 5 (mês de referência, só `expense`) e a slice Report que este documento estende.
- `.specs/STATE.md` - AD-010 (Tailwind sem Node), AD-011 (Playwright em `spec/system`), AD-013 (subcategoria de 1 nível).
