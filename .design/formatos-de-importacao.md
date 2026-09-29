# Formatos de importação

> Plan from this document. Each slice below carries its own shape - copy it, do not re-derive it.
> Status: confirmed by Daniel, 2026-09-28

## Situation

- Project: em construção. Os 6 slices de `.design/controle-de-gastos.md` estão entregues, falta CI e deploy, e a entrega da pós é em 2026-10-23. Ainda sem uso em produção.
- Decision: comprometida por Daniel em 2026-09-28. Substitui a Key decision 7 de `.design/controle-de-gastos.md` ("um importador por tipo de `Account`, banco novo = classe nova").
- In flight: copia o padrão de `DefaultCategories`, com padrões criados por usuário no cadastro e na mesma transação do `User`, e o escopo por `Current.user` (AD-005). Ficam fora deste documento as regras de valor, mês de referência e deduplicação (Key decisions 1, 2 e 4 do design original), que continuam valendo.
- At stake: médio. Substitui três importadores que funcionam e têm spec, a 25 dias da banca. Errar custa a importação real, não dados: reimportar continua sendo apagar o `Import`.

## Problem

Construção. O app foi prometido como extensível para bancos novos, mas essa extensibilidade só existe no código. Hoje um banco novo exige uma classe Ruby de 60 a 90 linhas, um valor novo no enum `Account#kind`, um label i18n, um fixture, uma spec e um deploy. Daniel quer demonstrar para a banca da pós que um formato novo entra por cadastro, sem código. Nenhum banco novo está previsto (Itaú e conta XP seguem sem transações): o motivo é demonstrar, não demanda de uso. O que complica é que os formatos atuais não são só padrões de texto:

- a fatura Nubank infere o ano pela data de vencimento, lê o sinal por um marcador `−` e exclui IOF do total conferido;
- a fatura XP tem o vencimento na linha abaixo do rótulo;
- o extrato é CSV com colunas nomeadas.

## Success

- Worked if: no ensaio da banca, Daniel cadastra pela tela um formato que não está entre os padrões, confere o resultado na prévia e importa um arquivo dele sem mudar código nem fazer deploy. E os três fixtures atuais (`nubank_checking.csv`, `nubank_card.pdf`, `xp_card.pdf`) produzem o mesmo resultado de hoje pelos formatos padrão.
- Going wrong: algum dos três fixtures deixa de produzir as mesmas linhas e totais; ou reproduzir um dos três exige uma coluna ou um valor de vocabulário usado só por ele e que só ele entende.
- Review: ensaio da banca, antes de 2026-10-23 - Daniel.

## Boundary

In: cadastro de formatos de importação por usuário (CSV e PDF com texto), os três formatos atuais como padrão criado no cadastro, prévia com arquivo de amostra, `Account` apontando para um formato em vez de um `kind`.

Out:
- OFX: é outro tipo de arquivo, que entra depois como valor novo de `file_type`.
- Código ou script cadastrado pelo usuário: executar código do usuário no servidor é inaceitável.
- Formatos compartilhados entre usuários ou papel de admin: não existe papel hoje, e os formatos são por usuário.
- Reprocessar transações já importadas quando o formato muda: reimportar é apagar o `Import` e enviar de novo.
- PDF escaneado ou com senha: continua fora, como no design original.

Unchanged: `imports`, `transactions`, `Imports::Process` (orquestração, transação e deduplicação), `Importers::Result`, `Importers::Row`, a regra de parcela em `Importers::Format`, `CategoryMatcher`, `PdfText`.

## Prior art

- Templates declarativos com vocabulário fixo. O invoice2data usa `keywords` para reconhecer o arquivo, regex por campo, `lines` com início, fim e padrão de linha, e `options` como `date_formats` e `decimal_separator`. Adotamos a mesma divisão: padrão é dado, comportamento é uma opção de um conjunto fechado.
- Falha conhecida: regex fornecida pelo usuário com backtracking catastrófico trava o worker. A Key decision 5 existe para evitar isso.
- O invoice2data também tem opções de normalização de texto (`remove_whitespace`, `remove_accents`). Não adotamos: as amostras são pt-BR com layout estável, e ninguém pediu.

## Shape

Um `ImportFormat` é um registro do usuário que descreve um formato de arquivo: os padrões (regex com grupos nomeados, nomes de coluna, texto de reconhecimento) mais um conjunto fechado de opções (formato de data, formato de valor, sinal). Ao importar, a `Account` do arquivo aponta para um `ImportFormat`, e um interpretador por `file_type` (CSV ou PDF) aplica o formato e devolve o mesmo `Importers::Result` de hoje. A decisão difícil de reverter é o vocabulário fechado: cada comportamento novo (outra inferência de ano, outro sinal) é código, e o que é padrão fica no banco de dados. Mudar essa fronteira depois de haver formatos cadastrados exige migrar cada um.

A versão mais pesada guardaria o formato como um pipeline aberto de regras filhas (extrair, transformar, filtrar) em tabela própria, para expressar qualquer comportamento sem código. Só compensa se chegassem bancos com comportamentos fora do vocabulário com frequência. Hoje são três formatos e nenhum novo previsto.

## Key decisions

1. **O padrão é dado; o comportamento é um vocabulário fechado em código.** Regex, nomes de coluna e texto de reconhecimento ficam em `import_formats`. O significado deles (ano inferido pelo vencimento, sinal invertido, total que exclui um prefixo) é um valor de enum interpretado pelo código. Um formato que precise de comportamento novo ganha um valor novo de vocabulário por código, nunca lógica guardada no banco de dados.
2. **Os três importadores viram três formatos padrão, e as classes deixam de existir.** O critério de aceite é a paridade: cada fixture atual produz, pelo formato padrão, as mesmas linhas, o mesmo vencimento e os mesmos totais impresso e conferido que as expectativas das specs atuais de `Importers::NubankChecking`, `NubankCard` e `XpCard`. Essas expectativas passam a valer para o formato, sem mudar os valores esperados.
3. **Um `ImportFormat` pertence a um usuário.** Os três padrões são criados na mesma transação do `User`, como as categorias. O formato de outro usuário responde 404 (AD-005). Editar os padrões de um usuário não afeta os de outro.
4. **Cada `Account` aponta para um `ImportFormat`, e esse vínculo não muda depois da criação** (como `kind` hoje). Um formato em uso por alguma `Account` não pode ser apagado. Editar um formato vale só para os próximos `Import`; transações já gravadas nunca são reprocessadas.
5. **Nenhum padrão cadastrado pode travar o processo.** Toda regex de formato roda com limite de tempo, tanto no job quanto na prévia. Se estourar, o `Import` termina `failed` com mensagem própria, e a prévia mostra o erro. Um formato com regex que não compila, ou sem os grupos nomeados obrigatórios, nunca é salvo.
6. **A prévia não grava nada.** Nenhum `Import`, nenhuma `Transaction`, nenhum arquivo guardado. Ela roda o mesmo interpretador do job, então o que a prévia mostra é o que a importação gravaria, exceto a deduplicação.

## Work

| Slice | Delivers | Status |
|---|---|---|
| [ImportFormat](#importformat) | CRUD de formatos por usuário, validação, três padrões no cadastro | open — 2 defaults taken |
| [Importers](#importers) | interpretadores CSV e PDF guiados por `ImportFormat`, com paridade nos três fixtures e limite de tempo | clear |
| [Account](#account) | `Account` escolhe um `ImportFormat`; `kind` e as três classes saem | clear |
| [Preview](#preview) | upload de amostra na tela do formato mostra linhas extraídas e totais | open — 1 default taken |

Order: ImportFormat → Importers → Account → Preview.

Already handled by existing code: fatura já importada, CSV sobreposto, tudo ou nada e apagar `Import` → `Imports::Process` (Key decisions 3 e 4 do design original).

Derivable from the repository, left to the plan: textos em português, formulário inválido volta com 422 e erro no campo, listagem alfabética, nome único por usuário sem diferenciar maiúsculas, tudo como `Category` e `Account` fazem; padrões criados como `DefaultCategories` faz, chamados por `UserRegistration`.

### ImportFormat

**Delivers** o cadastro dos formatos do usuário e os três padrões criados junto com o `User`. **Status: open.** É a porta: Key decision 1.

| State | What should happen | Caller sees |
|---|---|---|
| Cadastro de usuário | cria os três formatos padrão ("Conta Nubank", "Cartão Nubank", "Cartão XP") na mesma transação | - |
| Formato válido | salvo | redirect para `/import_formats` |
| Regex que não compila | nada salvo | 422, erro no campo com a mensagem do compilador |
| Falta grupo obrigatório | nada salvo | 422, "O padrão da linha precisa dos grupos description e amount" (ou o grupo que faltar) |
| Campo do outro `file_type` preenchido | ignorado e gravado como nulo | - |
| `day`/`month` sem padrão de vencimento | nada salvo | 422, "Datas sem ano precisam do padrão de vencimento" |
| Apagar formato em uso | nada apagado | redirect com alerta "Formato usado por N contas" |
| Formato de outro usuário | nada lido | 404 |

`GET /import_formats` · `GET /import_formats/new` · `POST /import_formats` `{name, file_type, ...colunas}` → `302 /import_formats` · `GET /import_formats/:id/edit` · `PATCH /import_formats/:id` → `302 /import_formats` · `DELETE /import_formats/:id` → `302 /import_formats`

Table `import_formats`; no existing table changes here (`accounts` changes in [Account](#account)).

| Column | Type | Null | References | Note |
|---|---|---|---|---|
| `user_id` | bigint | no | `users.id` | FK, indexado |
| `name` | string | no | | único por `user_id`, sem diferenciar maiúsculas |
| `file_type` | string | no | | `csv` \| `pdf` |
| `identification_text` | string | yes | | pdf: o texto extraído precisa conter isto, senão "arquivo não reconhecido" (XP: "Cartão XP") |
| `csv_header` | string | yes | | csv, obrigatório: cabeçalho exato (`Data,Valor,Identificador,Descrição`) |
| `date_column` | string | yes | | csv, obrigatório |
| `amount_column` | string | yes | | csv, obrigatório |
| `description_column` | string | yes | | csv, obrigatório |
| `identifier_column` | string | yes | | csv, opcional; vira `external_id` e habilita a deduplicação por linha |
| `due_date_pattern` | text | yes | | pdf, opcional; aplicado ao texto inteiro; grupos `date` ou `day`+`month`+`year`; sem match → "arquivo não reconhecido" |
| `section_pattern` | text | yes | | pdf, opcional; linhas antes do primeiro match são ignoradas; sem match → "arquivo não reconhecido" |
| `candidate_pattern` | text | yes | | pdf, obrigatório; linha que casa é uma transação |
| `line_pattern` | text | yes | | pdf, obrigatório; grupos `description`, `amount` e (`date` \| `day`+`month`); `credit` opcional; candidata que não casa → "Linha N não pôde ser lida" |
| `date_format` | string | no | | formato `strptime` para o grupo ou coluna `date` (`%d/%m/%Y`, `%d/%m/%y`); com `day`+`month`, o mês é abreviação pt (`JAN`…`DEZ`) e o ano vem do vencimento |
| `amount_format` | string | no | | `decimal_point` (`-85.40`) \| `decimal_comma` (`1.234,56`) |
| `sign` | string | no | | `as_is` \| `negate`; o grupo `credit`, quando casa, torna o valor positivo |
| `printed_total_pattern` | text | yes | | pdf, opcional; grupo `amount`; ausente → sem conferência de total |
| `total_excluded_prefix` | string | yes | | pdf, opcional; linhas cuja descrição começa com isto ficam fora do total conferido (Nubank: "IOF") |
| `created_at`, `updated_at` | datetime | no | | |

Os três padrões, em termos do vocabulário:
- Conta Nubank: `csv`, colunas `Data`/`Valor`/`Descrição`/`Identificador`, `%d/%m/%Y`, `decimal_point`, `as_is`.
- Cartão Nubank: `pdf`, vencimento por `day`+`month`+`year`, seção `TRANSAÇÕES`, linha com `day`+`month` e `credit`, `decimal_comma`, `negate`, total "Total de compras de todos os cartões", prefixo excluído `IOF`.
- Cartão XP: `pdf`, texto de reconhecimento "Cartão XP", vencimento por `date` na linha abaixo do rótulo (uma regex sobre o texto inteiro), `%d/%m/%y`, `decimal_comma` com sinal, `negate`, total "Despesas até a emissão desta fatura".

Alternatives considered:
- `jsonb` de configuração por `file_type`: vence se aparecerem mais de dois tipos de arquivo com campos disjuntos. Com dois tipos, colunas explícitas validam e aparecem no schema.
- Duas tabelas (`csv_formats`, `pdf_formats`): vence pelo mesmo motivo, mas exige associação polimórfica em `Account`.

Open, default taken:
1. Os usuários que já existem (o demo do seed e os dados locais de Daniel) recebem os três padrões por migração de dados. Default: sim, na mesma migração que troca `kind` (ver [Account](#account)).
2. Tela de edição com campos de regex crus e uma legenda dos grupos nomeados por campo. Default: sem editor visual; o público é quem escreve regex.

### Importers

**Delivers** dois interpretadores, CSV e PDF, que recebem um `ImportFormat` e um arquivo e devolvem `Importers::Result`, substituindo `Importers::NubankChecking`, `NubankCard` e `XpCard`. **Status: clear.** Key decisions 2 e 5.

| State | What should happen | Caller sees |
|---|---|---|
| Arquivo casa com o formato | linhas normalizadas; sinal pela Key decision 1 do design original, depois `sign` e `credit` | `Import` `completed` |
| CSV com cabeçalho diferente de `csv_header` | nada gravado | `failed`, "Arquivo não reconhecido como <nome do formato>" |
| PDF sem `identification_text`, sem match de vencimento ou sem seção | nada gravado | `failed`, "Arquivo não reconhecido como <nome do formato>" |
| Linha candidata que não casa com `line_pattern`, ou data/valor inválido | nada gravado | `failed`, "Linha N não pôde ser lida: <texto>" (mensagem atual) |
| Data sem ano cai depois do vencimento | ano anterior (regra atual do Nubank, agora do vocabulário `day`+`month`) | - |
| Descrição com "Parcela n/m" | mês de referência pelo vencimento (regra de `Importers::Format`, inalterada) | - |
| Regex estoura o limite de tempo | nada gravado | `failed`, "Padrão do formato demorou demais para ler o arquivo" |
| Total impresso diferente do conferido | importa e registra a diferença (comportamento atual) | aviso de divergência atual |

Na mensagem de arquivo não reconhecido, o nome do formato substitui o label de `kind`.

Alternatives considered: manter as três classes e adicionar só um interpretador genérico para formatos novos. Vence se o prazo apertar antes da paridade, mas deixa duas formas de importar e contradiz a Key decision 2.

### Account

**Delivers** a `Account` escolhendo um `ImportFormat` do usuário em vez de um `kind` fixo. **Status: clear.** Key decision 4.

| State | What should happen | Caller sees |
|---|---|---|
| Criar conta | escolhe entre os formatos do usuário, em ordem alfabética | redirect atual |
| Formato de outro usuário no parâmetro | nada criado | 422, erro no campo (como o `kind` inválido hoje) |
| Editar conta | o formato não aparece e não muda, mesmo se enviado | redirect atual |
| Import de uma conta | usa o formato da conta | - |

Table `accounts`: `kind` (string, não nulo) → `import_format_id` (bigint, não nulo, FK `import_formats.id`, indexado). A migração cria os três padrões para cada `User` existente, liga cada `Account` ao padrão que corresponde ao seu `kind` e remove `kind`. É irreversível: no `down`, o formato não volta a ser `kind`.

```mermaid
erDiagram
  User ||--o{ ImportFormat : owns
  User ||--o{ Account : owns
  ImportFormat ||--o{ Account : "reads files for"
  Account ||--o{ Import : receives
  Import ||--o{ Transaction : creates
```

### Preview

**Delivers** na tela de edição do formato, o envio de um arquivo de amostra mostra as linhas extraídas, o vencimento e os totais, sem gravar nada. **Status: open.** Key decision 6.

| State | What should happen | Caller sees |
|---|---|---|
| Amostra reconhecida | nada gravado | 200, tabela de linhas (data, descrição, valor, mês de referência) + vencimento + total impresso e conferido + divergência |
| Arquivo não reconhecido, linha ilegível ou tempo estourado | nada gravado | 422, a mesma mensagem que o `Import` mostraria |
| Sem arquivo, extensão diferente de csv/pdf ou maior que 5 MB | nada lido | 422, mensagens atuais de `Import` |
| Formato de outro usuário | nada lido | 404 |

`POST /import_formats/:import_format_id/preview` `{file}` → `200` página com o resultado

Processamento síncrono na requisição: com o limite de 5 MB e o limite de tempo da Key decision 5, não passa pelo Solid Queue.

Alternatives considered: prévia com os valores ainda não salvos do formulário. Vence se iterar sobre a regex ficar lento na prática, mas exige enviar o formulário inteiro com o arquivo para outra rota.

Open, default taken:
1. A prévia roda o formato salvo, não os campos ainda não salvos do formulário. O ciclo é editar, salvar e testar.

## Sources

- `.design/controle-de-gastos.md` - Key decision 7 substituída; Key decisions 1 a 4 mantidas.
- `.specs/STATE.md` - AD-004 substituída por este documento; AD-005 (escopo por usuário) aplicada aos formatos.
- [invoice2data - Tutorial for Template Creation](https://invoice2data.readthedocs.io/latest/tutorial.html) - vocabulário de templates (keywords, lines, options).
- [invoice2data - Reference](https://invoice2data.readthedocs.io/latest/reference.html) - opções `date_formats`, `decimal_separator`.
