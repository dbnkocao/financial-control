# Controle de gastos mensais

> Plan from this document. Each slice below carries its own shape - copy it, do not re-derive it.
> Status: confirmed by Daniel, 2026-09-24

## Situation

- Project: não entregue - repositório vazio, só configurações de agentes; nenhum código Rails ainda.
- Decision: comprometida por Daniel como projeto de conclusão da pós em Rails, entrega em 2026-10-23; restrições do curso: Ruby e Rails na versão estável segura mais recente, autenticação sem gem (recursos nativos do Rails), monolito Hotwire/Stimulus, RSpec + Playwright (Playwright só no caminho feliz), Solid Queue para processamento assíncrono, princípios SOLID.
- In flight: nada a copiar como precedente; conta Itaú e conta XP ficam fora (sem transações hoje).
- At stake: baixo - um usuário, dados reimportáveis a partir dos arquivos do banco; o custo real de errar é o prazo de 4 semanas.

## Problem

Daniel não sabe onde gasta o dinheiro por categoria. O substituto hoje é ler a fatura dos 2 cartões e o extrato da conta inteiros, sem classificar nada, e abandonar a análise. São cerca de 100 transações por mês (estimativa dele), somando 3 fontes: conta Nubank (CSV), cartão Nubank (PDF) e cartão XP (PDF). Com esse volume, digitar tudo na mão não se sustenta. As fontes também se cruzam: a conta paga as duas faturas, então somar as fontes ingenuamente conta o mesmo gasto duas vezes. Existem apps prontos com Open Finance que resolvem o controle, mas não resolvem o segundo objetivo, que é demonstrar os conceitos da pós.

## Success

- Worked if: depois de 3 meses de uso real, Daniel responde "quanto gastei na categoria X no mês Y" para qualquer mês só pelo app, sem abrir extrato ou fatura.
- Going wrong: importar e categorizar um mês completo das 3 fontes leva mais de 30 minutos; a partir do 2º mês, mais de 20 transações por mês ainda caem em "Sem categoria".
- Review: 2027-01-31 (fim do 3º mês de uso após a entrega) - Daniel.

## Boundary

In: cadastro e login próprios; importação de extrato CSV da conta Nubank e de fatura em PDF do cartão Nubank e do cartão XP; categorização manual e por regra de descrição (inclusive Pix recorrente); relatório mensal por categoria e histórico mês a mês.

Out: orçamento ou limite por categoria - não é a pergunta que Daniel quer responder. Conexão direta com banco via Open Finance - regulada, exige credenciamento. Conta Itaú e conta XP - sem transações hoje; entram depois como novo importador. PDF protegido por senha ou escaneado (imagem) - as amostras são texto extraível. Categorização por IA - fora dos conceitos do curso e do prazo. Mais de um usuário por conjunto de dados (família, casal) - uso individual. Investimentos e saldo de conta.

Unchanged: nada existe ainda.

## Shape

O registro central é a `Transaction`, uma linha de extrato ou fatura normalizada: valor em centavos com sinal, data original e mês de referência. Cada uma pertence a uma `Account` e a um `Import`. A operação principal é o `Import`: o arquivo enviado é processado em job, pelo importador que corresponde ao tipo da `Account`, e grava tudo ou nada. Na mesma gravação, a `CategoryRule` categoriza o que casar com uma regra. A porta difícil de reabrir é a convenção de valor e de mês de referência (Key decisions 1 e 2): depois que houver meses de histórico, mudá-la exige reimportar tudo.

A versão mais pesada guardaria as linhas brutas de cada arquivo numa tabela de staging, para reprocessar quando um parser tiver bug. Só compensa se reimportar fosse caro. Aqui reimportar é apagar o `Import` e enviar o arquivo de novo, com um único usuário.

## Key decisions

1. **Valor é inteiro em centavos, negativo é saída e positivo é entrada, em todas as fontes.** Cada importador converte para essa convenção: na fatura, compra vira negativo, e estorno e pagamento viram positivo. Relatórios e regras nunca olham a fonte para interpretar o sinal.
2. **Todo `Transaction` tem um mês de referência, e relatórios agrupam só por ele.** Conta e compra à vista no cartão usam o mês da data da linha. Parcela ("Parcela 3/10") usa o mês de vencimento da fatura em que foi cobrada, nunca a data da compra original. A data original fica guardada à parte.
3. **Um `Import` grava todas as suas transações ou nenhuma.** Se o arquivo não é reconhecido, uma linha não é interpretável ou a fatura já foi importada, o `Import` termina `failed`, com a mensagem de erro e zero transações. Apagar um `Import` apaga as transações dele.
4. **Nada é contado duas vezes.** Na conta, a linha com `external_id` (o `Identificador` do CSV) já existente naquela `Account` é ignorada, e o `Import` conclui informando quantas entraram e quantas foram ignoradas. No cartão, a unidade é a fatura: só pode existir um `Import` `completed` por `Account` e data de vencimento. Não existe deduplicação por linha na fatura, porque duas compras iguais no mesmo dia são legítimas.
5. **Relatórios somam só categorias de tipo `expense`. Transação sem categoria conta como "Sem categoria", nunca some do total.** Pagamento de fatura, transferência entre contas próprias e receita ficam em categorias de tipo `transfer` ou `income` e saem dos relatórios. Estorno categorizado numa categoria `expense` abate dela.
6. **Regra nunca sobrescreve categorização manual.** `CategoryRule` casa por trecho da descrição, sem diferenciar maiúsculas; se várias casam, vence o padrão mais longo. A regra é aplicada às transações novas de cada `Import` e, quando é criada, às transações ainda sem categoria.
7. **Um importador por tipo de `Account`, com a mesma saída.** Cada importador recebe o arquivo e devolve linhas normalizadas (data, descrição, centavos, mês de referência, `external_id` opcional, vencimento da fatura opcional). O Itaú entra depois como novo tipo e novo importador, sem mudar `Import`, `Transaction` nem as regras.
8. **Todo dado pertence a um usuário, e registro de outro usuário responde 404.** Tudo é acessado a partir do usuário da sessão, via `Account` e `Category`.

## Work

| Slice | Delivers | Status |
|---|---|---|
| [Authentication](#authentication) | cadastro, login, logout, recuperação de senha, sem gem | clear |
| [Account](#account) | CRUD das fontes com tipo de importador | clear |
| [Category](#category) | categorias padrão criadas no cadastro, CRUD com tipo | open — 2 defaults taken |
| [Import](#import) | upload, processamento em Solid Queue, 3 importadores, deduplicação | open — 3 defaults taken |
| [Categorization](#categorization) | fila "Sem categoria", categorizar com Turbo, criar `CategoryRule` a partir da transação | clear |
| [Report](#report) | gasto por categoria no mês e histórico mês × categoria | open — 2 defaults taken |

Order: Authentication → Account → Category → Import → Categorization → Report.

Derivable, left to the plan: textos de interface em português; formato de dinheiro `R$ 1.234,56`; datas `dd/mm/aaaa`; listas de transação por data decrescente; formulário inválido volta com 422 e erros no campo; testes Playwright cobrem só a jornada cadastro → conta → importação → categorização → relatório.

Fixtures de teste são amostras anonimizadas. Os arquivos de `tmp/samples/` têm dados reais e nunca entram no repositório: `.gitignore` com `tmp/` antes do primeiro commit.

### Authentication

**Delivers** cadastro, login, logout e recuperação de senha com o gerador de autenticação nativo do Rails e `has_secure_password`, sem gem. **Status: clear.**

| State | What should happen | Caller sees |
|---|---|---|
| Cadastro válido | cria `User`, abre sessão, cria categorias e regras padrão (ver Category) | redirect para `/accounts/new` |
| E-mail já cadastrado | nada é criado | 422, "E-mail já cadastrado" |
| Login inválido | nenhuma sessão | 422, mensagem genérica, sem dizer qual campo errou |
| Rota autenticada sem sessão | nada é lido | redirect para `/session/new` |
| Senha esquecida | e-mail com link de redefinição; resposta igual exista ou não o e-mail | redirect com aviso |

`GET/POST /registration` `{email_address, password, password_confirmation}` → `302 /accounts/new`
`GET/POST/DELETE /session` e `/passwords` como o gerador cria.

Tables `users`, `sessions` como o gerador de autenticação cria. Nenhuma coluna extra.

### Account

**Delivers** as fontes de dados do usuário, cada uma com o tipo que escolhe o importador. **Status: clear.**

| State | What should happen | Caller sees |
|---|---|---|
| Primeiro acesso, sem conta | lista vazia com chamada para criar | página com botão "Nova conta" |
| Nome repetido para o mesmo usuário | recusado | 422 |
| Apagar conta com transações | apaga conta, imports e transações dela, depois de confirmação | redirect para `/accounts` |

`resources :accounts` (index, new, create, edit, update, destroy); `kind` não muda depois de criado.

Table `accounts`; no existing table changes.

| Column | Type | Null | References | Note |
|---|---|---|---|---|
| `user_id` | bigint | no | `users.id` | |
| `name` | string | no | | único por `user_id` |
| `kind` | string | no | | enum `nubank_checking`, `nubank_card`, `xp_card`; imutável |

### Category

**Delivers** categorias do usuário com tipo, criadas no cadastro com uma lista padrão editável. **Status: open.**

| State | What should happen | Caller sees |
|---|---|---|
| Cadastro | cria as categorias padrão e as `CategoryRule` padrão na mesma transação do `User` | - |
| Nome repetido | recusado | 422 |
| Apagar categoria em uso | transações dela voltam para "Sem categoria"; regras dela são apagadas | redirect para `/categories` |

`resources :categories` (index, new, create, edit, update, destroy).

Table `categories`; no existing table changes.

| Column | Type | Null | References | Note |
|---|---|---|---|---|
| `user_id` | bigint | no | `users.id` | |
| `name` | string | no | | único por `user_id` |
| `kind` | string | no | | enum `expense`, `transfer`, `income` (Key decision 5) |

1. Lista padrão - `expense`: Mercado, Alimentação fora, Transporte, Moradia, Saúde, Assinaturas, Compras, Lazer, Educação, Pets, Outros; `transfer`: Transferência; `income`: Receita.
2. Regras padrão, todas para Transferência - "Pagamento de fatura", "Pagamento em ", "Pagamentos Validos Normais", "Pagamento de boleto efetuado - BANCO XP" (strings lidas nas amostras de conta Nubank, fatura Nubank e fatura XP).

### Import

**Delivers** o envio de um arquivo para uma `Account`, processado em job Solid Queue, que grava transações normalizadas e já categorizadas por regra. **Status: open.** É a porta: Key decisions 1 a 4 e 7 vivem aqui.

| State | What should happen | Caller sees |
|---|---|---|
| Sem nenhuma `Account` | upload indisponível | chamada para criar conta |
| Upload aceito | `Import` `pending`, job enfileirado | redirect para `/imports/:id`; status atualiza via Turbo Stream |
| Arquivo não reconhecido para o tipo da conta (ex.: fatura XP numa conta `nubank_card`) | `failed`, zero transações | "Arquivo não reconhecido como <tipo da conta>" |
| Fatura já importada (mesma conta e vencimento) | `failed`, zero transações | "Fatura com vencimento em dd/mm/aaaa já importada" |
| CSV da conta com período sobreposto | linhas com `external_id` existente ignoradas | "N importadas, M já existentes" |
| Fatura de janeiro com compras de dezembro (datas sem ano no PDF Nubank) | ano deduzido do período da fatura | datas corretas no ano anterior |
| Parcela | mês de referência = mês de vencimento da fatura (Key decision 2) | - |
| Linha de IOF, estorno, pagamento | importadas como transações comuns; sinal pela Key decision 1 | - |
| Importado o arquivo errado | apagar o `Import` apaga as transações dele | redirect para `/imports` |

`GET /imports` · `GET /imports/new` · `POST /imports` `{account_id, file}` → `302 /imports/:id` · `GET /imports/:id` · `DELETE /imports/:id` → `302 /imports`

Tables `imports`, `transactions`, e as do Active Storage para o arquivo; no existing table changes.

`imports`

| Column | Type | Null | References | Note |
|---|---|---|---|---|
| `account_id` | bigint | no | `accounts.id` | |
| `status` | string | no | | enum `pending`, `processing`, `completed`, `failed` |
| `statement_due_on` | date | yes | | vencimento da fatura; nulo para conta; no máximo um `completed` por (`account_id`, `statement_due_on`) |
| `imported_count` | integer | no | | default 0 |
| `skipped_count` | integer | no | | default 0 |
| `error_message` | string | yes | | preenchido só em `failed` |

`transactions`

| Column | Type | Null | References | Note |
|---|---|---|---|---|
| `account_id` | bigint | no | `accounts.id` | |
| `import_id` | bigint | no | `imports.id` | apagado junto com o `Import` |
| `category_id` | bigint | yes | `categories.id` | nulo = "Sem categoria" |
| `category_source` | string | yes | | enum `rule`, `manual`; nulo se sem categoria (Key decision 6) |
| `occurred_on` | date | no | | data da linha no arquivo |
| `reference_month` | date | no | | sempre dia 1; índice; Key decision 2 |
| `description` | string | no | | como veio no arquivo |
| `amount_cents` | bigint | no | | Key decision 1 |
| `external_id` | string | yes | | `Identificador` do CSV; único por `account_id` quando presente |

```mermaid
erDiagram
  User ||--o{ Account : owns
  User ||--o{ Category : owns
  User ||--o{ CategoryRule : owns
  Account ||--o{ Import : receives
  Import ||--o{ Transaction : creates
  Account ||--o{ Transaction : holds
  Category |o--o{ Transaction : classifies
  Category ||--o{ CategoryRule : targets
```

```mermaid
stateDiagram-v2
  [*] --> pending: POST /imports
  pending --> processing: job inicia
  processing --> completed: todas as linhas gravadas
  processing --> failed: arquivo não reconhecido, linha inválida ou fatura já importada
```

```mermaid
sequenceDiagram
  participant C as Browser
  participant W as Controller
  participant J as Job (Solid Queue)
  participant I as Importador do kind
  participant DB
  C->>W: POST /imports (account_id, file)
  alt account de outro usuário
    W-->>C: 404 — nada gravado
  end
  W->>DB: Import pending + arquivo
  W-->>C: 302 /imports/:id
  J->>I: arquivo
  alt não reconhecido ou linha inválida
    I-->>J: erro
    J->>DB: Import failed + mensagem — zero transações
  end
  I-->>J: linhas normalizadas + vencimento
  J->>DB: BEGIN
  alt fatura com mesmo vencimento já completed
    J->>DB: ROLLBACK — nenhuma transação
    J->>DB: Import failed "já importada"
  else
    J->>DB: insere transações novas (ignora external_id existente), aplica CategoryRule, Import completed com contagens
    J->>DB: COMMIT
  end
  J-->>C: Turbo Stream com status final
```

Alternatives considered: pedir ao usuário o mês da fatura no upload em vez de lê-lo do PDF - ganha se algum layout não trouxer o vencimento em texto; os dois atuais trazem.

1. Extração de texto do PDF - default: texto com layout preservado; `pdftotext -layout` (poppler) extraiu as duas amostras linha a linha. Uma biblioteca Ruby pura evita a dependência de sistema no deploy, mas não foi testada com as amostras.
2. Conferência do total - default: soma das compras interpretadas comparada ao total de compras que a fatura imprime; se divergir, o `Import` conclui mostrando a diferença, sem falhar. Troca para falhar quando os dois parsers estiverem estáveis.
3. Tamanho e tipo do arquivo - default: aceita `.csv` e `.pdf` até 5 MB; outro tipo é recusado no upload com 422.

### Categorization

**Delivers** a fila de transações sem categoria e a categorização uma a uma com Turbo, com atalho para transformar a escolha em `CategoryRule`. **Status: clear.**

| State | What should happen | Caller sees |
|---|---|---|
| Fila vazia | nada pendente | "Tudo categorizado" com link para o relatório |
| Categorizar uma transação | grava `category_id`, `category_source = manual` | a linha sai da fila via Turbo Stream, e aparece a oferta "Criar regra para '<trecho>'?" |
| Criar regra | grava `CategoryRule` e aplica às transações sem categoria (Key decision 6) | "Regra criada, N transações categorizadas" |
| Pix recorrente | regra com o nome do destinatário como padrão | igual a qualquer regra |
| Padrão repetido | recusado | 422 |
| Recategorizar uma transação já categorizada | sobrescreve, vira `manual` | linha atualizada |
| Apagar regra | transações já categorizadas por ela continuam como estão | redirect para `/category_rules` |

`GET /transactions` `?month=&category_id=&uncategorized=1` · `PATCH /transactions/:id` `{category_id}` → Turbo Stream · `resources :category_rules` (index, create, edit, update, destroy); `POST /category_rules` `{pattern, category_id}` → Turbo Stream com a contagem.

Table `category_rules`; no existing table changes.

| Column | Type | Null | References | Note |
|---|---|---|---|---|
| `user_id` | bigint | no | `users.id` | |
| `category_id` | bigint | no | `categories.id` | |
| `pattern` | string | no | | trecho da descrição, sem diferenciar maiúsculas; único por `user_id` |

Alternatives considered: regra por expressão regular - ganha se trechos simples deixarem de distinguir descrições; nas amostras, trechos bastam.

### Report

**Delivers** o gasto por categoria de um mês e o histórico mês × categoria, só com categorias `expense` (Key decision 5). **Status: open.**

| State | What should happen | Caller sees |
|---|---|---|
| Mês sem transações | nada a somar | estado vazio com link para `/imports/new` |
| Mês com transações sem categoria | "Sem categoria" aparece como linha do total | aviso com link para `/transactions?uncategorized=1&month=` |
| Clicar numa categoria ou célula | lista filtrada | `/transactions?month=&category_id=` |
| Histórico | últimos 12 meses com dado, categorias nas linhas, meses nas colunas, total por mês | tabela |

`GET /reports/:month` (`aaaa-mm`) · `GET /reports` (histórico); `GET /` redireciona para o mês corrente.

1. Visualização - default: tabelas no mês e no histórico, sem gráfico. Um gráfico de barras via Stimulus fica para depois da entrega, se sobrar prazo.
2. Mês inicial - default: o mês corrente; se não tiver dados, o mais recente que tiver.
