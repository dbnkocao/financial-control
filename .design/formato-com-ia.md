# Formato com IA

> Plan from this document. Each slice below carries its own shape - copy it, do not re-derive it.
> Status: confirmed by Daniel, 2026-11-09

## Situation

- Project: em construção, sem deploy. A banca da pós já passou (2026-10-23). O app é usado só localmente, por Daniel.
- Decision: comprometida por Daniel em 2026-11-09, nesta sessão. A biblioteca (RubyLLM) e o modelo definido na configuração da app vieram no pedido.
- In flight: segue `.design/formatos-de-importacao.md`, cujas Key decisions 1 (padrão é dado, comportamento é vocabulário fechado) e 5 (limite de tempo de regex) valem sem mudança. Também segue o engine `Telemetry` (AD-014) para os eventos. Ficam fora a deduplicação e o mês de referência, que continuam em `Imports::Process` e `Importers::Format`.
- At stake: baixo para médio. A troca de escopo de `imports` (Key decision 2) é a única parte cara de desfazer. O resto é um caminho novo ao lado do atual.

## Problem

Construção, com o objetivo de aprender e demonstrar. Hoje, para um banco novo, Daniel escreve à mão as regex de um `ImportFormat` (linha, vencimento, seção, total), salva, testa na prévia e repete. Depois cria a `Account` e então importa. São três telas e um ciclo de tentativa e erro com regex, o que é exatamente o passo que um modelo de linguagem consegue propor a partir do próprio arquivo. Nenhum banco novo está previsto, então não há dor medida: o motivo é explorar integração com LLM em Rails (RubyLLM) e demonstrar o app lendo um banco desconhecido sem ninguém escrever regex.

## Success

- Worked if: com um modelo configurado, os três fixtures (`nubank_checking.csv`, `nubank_card.pdf`, `xp_card.pdf`), importados pela opção de IA por um usuário sem os formatos padrão, terminam `completed`, com as mesmas linhas e totais dos formatos padrão. E um arquivo real de um banco fora dos padrões importa sem ninguém escrever regex.
- Going wrong: os PDFs só passam na terceira tentativa ou terminam `failed` por divergência de total. Isso aparece no evento de cada tentativa no Grafana.
- Review: depois das primeiras importações reais com a opção de IA - Daniel.

## Boundary

In: opção "Nova conta com IA" na tela de importação; geração em segundo plano de um `ImportFormat` a partir do arquivo enviado; criação automática do formato e da `Account` quando o arquivo é lido e o total confere; modelo definido na configuração da app; um evento por tentativa.

Out:
- Reconhecer o arquivo com um formato que já existe: é outra funcionalidade. Escolher a IA significa dizer que o banco é novo.
- Tela de revisão ou confirmação da proposta: o resultado é `completed` ou `failed`, e corrigir é editar o formato depois ou importar de novo.
- Escolher o modelo na tela: o modelo vem só da configuração da app.
- Guardar a conversa com o modelo (prompts e respostas) em tabela: o evento de telemetria basta para comparar modelos.
- A IA ler as transações diretamente, sem formato: o pedido é criar um padrão, e o padrão é o que reimporta os próximos arquivos sem IA.
- Mascarar dados antes de enviar ao provedor: para não mandar nada para fora, use um modelo local.

Unchanged: `import_formats` (nenhuma coluna nova), `Importers::Csv`, `Importers::Pdf`, `Importers::Result`, `ImportFormats::Preview`, o fluxo de importação com uma `Account` existente, `accounts` e o `attr_readonly` de `import_format_id`.

## Prior art

- Saída estruturada com schema (RubyLLM `with_schema`, resposta em `response.parsed`). Adotamos: o schema é o vocabulário de `ImportFormat`, com as enums fechadas como `enum`.
- Falha documentada: o suporte a schema varia por modelo e provedor (no DeepSeek em Chat Completions vira modo JSON, que não garante os campos). A Key decision 3 existe por isso: a resposta é sempre validada pelo próprio `ImportFormat`, nunca confiada ao schema.
- O RubyLLM já retenta sozinho erros transitórios (`RateLimitError`, `ServerError`, `ServiceUnavailableError`, `OverloadedError`, timeouts), com `max_retries` 3. As nossas tentativas (Key decision 4) são outra coisa: elas reenviam ao modelo o erro de conteúdo.
- O RubyLLM também oferece persistência de conversas (`acts_as_chat`). Não adotamos: ver Shape.

## Shape

Um `Import` passa a poder nascer sem `Account`. Ele carrega o nome da conta pedida e pertence diretamente ao `User`. O job gera um `ImportFormat` pela IA, lê o arquivo com esse formato e, se o arquivo for lido e o total conferir, grava formato, conta e transações juntos. A porta é o escopo de `imports`: ele deixa de passar por `accounts` e ganha `user_id`, e desfazer isso depois exige que todo `Import` volte a ter conta. A versão mais pesada guardaria cada conversa com o modelo nas tabelas do RubyLLM (`acts_as_chat`), com uma tela para comparar modelos. Ela só compensa se a comparação precisar acontecer dentro do app. Hoje o evento por tentativa no Grafana já responde isso.

## Key decisions

1. **A IA só preenche dados de `ImportFormat`, nunca escreve comportamento.** A resposta do modelo é o conjunto de colunas de `import_formats`, com `file_type`, `amount_format` e `sign` restritos aos valores das enums. Ela passa pelas mesmas validações de um formato digitado (regex que compila, grupos obrigatórios) e roda com o mesmo limite de tempo de regex. É a Key decision 1 de `.design/formatos-de-importacao.md` aplicada a quem preenche.
2. **Todo `Import` pertence a um `User` por `imports.user_id`, e `account_id` passa a aceitar nulo.** O escopo do usuário (AD-005) passa a ser direto, não por `accounts`, porque um `Import` gerado por IA que falhou nunca terá conta e ainda precisa aparecer e poder ser apagado. Um `Import` sem conta existe só pelo caminho da IA, e todo `Import` `completed` tem conta.
3. **Um formato gerado só é aceito se ler o arquivo inteiro e conferir o total.** No PDF, o formato precisa ter padrão de total impresso, o total conferido tem que ser igual ao impresso e o arquivo tem que ter ao menos uma linha. No CSV, todas as linhas têm que ser lidas e o arquivo tem que ter ao menos uma linha. Se não, é falha da tentativa. A divergência que hoje só gera um aviso num formato existente é falha no caminho da IA.
4. **No máximo três chamadas ao modelo por `Import`.** Uma falha de conteúdo (resposta fora do schema, validação, leitura ou total) volta para o modelo na chamada seguinte. Depois da terceira, o `Import` termina `failed` com a mensagem da última falha. Erros do provedor (sem chave, 401, contexto excedido) terminam `failed` na hora, sem gastar tentativa.
5. **Formato, conta e transações são gravados juntos ou nada é gravado.** O sucesso cria `ImportFormat` e `Account`, liga o `Import` à conta e insere as transações numa única transação de banco. Uma falha em qualquer ponto não deixa formato nem conta órfãos. Não copie a ordem atual de `Imports::Process`, que grava `statement_due_on` antes da transação: aqui nada é gravado no `Import` antes do sucesso, exceto o status e a mensagem de falha.
6. **O que vai para o provedor é o texto completo do arquivo, até 30 KB.** No PDF é o texto extraído por `PdfText`, e no CSV é o conteúdo cru. O que passa de 30 KB é cortado. Não há mascaramento: para não mandar nada para fora, configure um modelo local (Ollama, pelo RubyLLM).
7. **O modelo é definido só na configuração da app, e sem modelo a opção não aparece.** `IMPORT_FORMAT_AI_MODEL` define o modelo, e a chave do provedor vem de credentials ou ENV, conforme o provedor. Sem modelo definido, a tela de importação fica como hoje, e um `POST` com a opção de IA é recusado.

## Work

| Slice | Delivers | Status |
|---|---|---|
| [Import](#import) | upload com a opção de IA, `Import` do usuário sem conta, listagem e detalhe | open — 2 defaults taken |
| [ImportFormats::Generation](#importformatsgeneration) | chamada ao RubyLLM com schema, até 3 tentativas, validação, leitura e conferência de total, evento por tentativa | open — 2 defaults taken |
| [Imports::Process](#importsprocess) | caminho sem conta no job: gera o formato e grava formato, conta e transações juntos | clear |

Order: Import → ImportFormats::Generation → Imports::Process.

Already handled by existing code: fatura já importada e CSV sobreposto → `Imports::Process` (a nova conta não tem `Import` anterior, então não se aplicam no primeiro import); apagar `Import` `failed` → `ImportsController#destroy`; regex lenta → limite de tempo já configurado; status ao vivo na tela → broadcast Turbo atual de `Imports::Process`.

Derivable from the repository, left to the plan: textos em português, formulário inválido volta com 422 e erro no campo, mensagens de arquivo (.csv/.pdf, 5 MB) - tudo como `Import` e `Account` fazem hoje; a configuração do RubyLLM num initializer, como `cypress_on_rails`.

### Import

**Delivers** a opção "Nova conta com IA" na tela de importação e o `Import` pertencendo ao usuário. **Status: open.** É a porta: Key decision 2.

| State | What should happen | Caller sees |
|---|---|---|
| Sem modelo configurado | opção não aparece; `POST` com a opção é recusado | tela de hoje; 422 se forçado |
| Opção de IA marcada | campo "Nome da conta" obrigatório no lugar do seletor de conta | - |
| Nome vazio | nada gravado | 422, erro no campo |
| Nome já usado por uma `Account` ou um `ImportFormat` do usuário | nada gravado, nenhuma chamada à IA | 422, "Nome já em uso" |
| Arquivo válido | `Import` `pending` sem conta, com `new_account_name`, e job enfileirado | redirect para `/imports/:id` |
| Sem nenhuma conta cadastrada e com modelo configurado | a tela de importação aparece com a opção de IA, em vez do estado vazio "Cadastre uma conta" | - |
| Listagem e detalhe de `Import` sem conta | mostra `new_account_name` no lugar do nome da conta | - |
| `Import` de outro usuário | nada lido | 404 |

`POST /imports` `{import: {file, account_id}}` (como hoje) ou `{import: {file, new_account_name}}` (opção de IA) → `302 /imports/:id`

Table `imports`:

| Column | Type | Null | References | Note |
|---|---|---|---|---|
| `user_id` | bigint | no | `users.id` | novo; FK, indexado; preenchido a partir de `accounts.user_id` nas linhas existentes |
| `account_id` | bigint | sim (antes: não) | `accounts.id` | nulo só enquanto o `Import` de IA não termina, ou quando ele falha |
| `new_account_name` | string | yes | | novo; preenchido só no caminho da IA; vira o nome da `Account` e do `ImportFormat` |

O índice único parcial `index_imports_one_completed_statement` (`account_id`, `statement_due_on`, só em `completed`) continua igual.

```mermaid
erDiagram
  User ||--o{ Import : owns
  User ||--o{ Account : owns
  User ||--o{ ImportFormat : owns
  ImportFormat ||--o{ Account : "reads files for"
  Account |o--o{ Import : receives
  Import ||--o{ Transaction : creates
```

Alternatives considered: criar a `Account` já no upload, com o formato preenchido depois. Venceria se `import_format_id` pudesse mudar, mas ele é `attr_readonly` e não pode ser nulo (Key decision 4 do design anterior), e uma falha deixaria uma conta órfã.

Open, default taken:
1. O status enquanto a IA trabalha é o `processing` de hoje, mas com o label "Gerando formato com IA" quando o `Import` não tem conta. Default: sim, sem valor novo no enum.
2. Uma `Import` com conta exige que a conta seja do mesmo usuário. Default: `user_id` vem sempre de `Current.user`, e `account_id` é buscado em `Current.user.accounts`, como hoje.

### ImportFormats::Generation

**Delivers** a geração de um `ImportFormat` não salvo a partir do arquivo de um `Import`, aceito só pela Key decision 3. **Status: open.** Key decisions 1, 3, 4, 6 e 7.

| State | What should happen | Caller sees |
|---|---|---|
| Resposta válida, arquivo lido, total confere | devolve o formato não salvo, já testado, e o resultado da leitura | - |
| Resposta fora do schema ou com valor fora das enums | falha de tentativa; o erro vai para a próxima chamada | - |
| Regex que não compila ou sem grupo obrigatório | falha de tentativa com a mensagem da validação de `ImportFormat` | - |
| Arquivo não reconhecido, linha ilegível ou tempo estourado | falha de tentativa com a mensagem de `Importers::FailureMessage` | - |
| PDF sem padrão de total impresso | falha de tentativa, "O formato precisa do padrão de total da fatura" | - |
| Total divergente | falha de tentativa, "Total lido R$ X difere do impresso R$ Y" | - |
| Nenhuma linha lida | falha de tentativa, "Nenhuma transação encontrada no arquivo" | - |
| Três falhas | para | `Import` `failed`, mensagem da última falha |
| Chave ausente, 401/403 ou contexto excedido | para sem nova tentativa | `Import` `failed`, "Não foi possível usar o modelo <modelo>: <motivo>" |
| Cada chamada | evento `import_format_generation.attempt` com modelo, número da tentativa, resultado e tokens de entrada e saída | linha no Grafana (AD-014) |

O schema da resposta tem os campos de `import_formats` menos `name`, `user_id` e timestamps. `file_type` vem da extensão do arquivo, não do modelo.

Alternatives considered: deixar o modelo também decidir `file_type`. Venceria com um terceiro tipo de arquivo ambíguo pela extensão, mas hoje a extensão já decide entre csv e pdf.

Open, default taken:
1. As instruções ao modelo descrevem o vocabulário a partir da mesma legenda de grupos nomeados da tela de formato, e incluem os três formatos padrão como exemplos. Default: sim. O plano define o texto.
2. Provedor para modelo que o registro do RubyLLM não conhece (ex.: modelo local no Ollama): `IMPORT_FORMAT_AI_PROVIDER` opcional, que aceita o modelo sem consultar o registro. Default: sim, só quando definido.

### Imports::Process

**Delivers** o caminho do job para `Import` sem conta: gerar, depois gravar formato, conta e transações juntos. **Status: clear.** Key decision 5.

| State | What should happen | Caller sees |
|---|---|---|
| `Import` com conta | caminho atual, sem mudança | como hoje |
| Geração aceita | `ImportFormat` e `Account` com `new_account_name`, `Import` ligado à conta, transações inseridas com as regras de categoria, tudo numa transação | `completed`, "N importadas" |
| Geração falha | nada além do status e da mensagem | `failed` com a mensagem |
| Nome tomado entre o upload e o fim | rollback; nenhum formato nem conta | `failed`, "Nome já em uso" |
| Erro inesperado | rollback | `failed`, "Erro inesperado ao processar o arquivo" (mensagem atual) |

```mermaid
sequenceDiagram
  participant J as ImportJob
  participant P as Imports::Process
  participant G as ImportFormats::Generation
  participant L as RubyLLM
  participant DB
  J->>P: Import sem conta
  P->>DB: status processing · broadcast
  loop até 3 tentativas
    G->>L: texto do arquivo + vocabulário + erro anterior
    L-->>G: campos de ImportFormat
    G->>G: valida · lê o arquivo · confere o total
  end
  alt nenhuma tentativa aceita, ou erro do provedor
    P->>DB: status failed + mensagem — nada mais gravado
  else aceita
    P->>DB: BEGIN · ImportFormat · Account · Import.account · Transactions · completed
    alt nome já usado por outro registro
      P->>DB: ROLLBACK — nem formato nem conta
      P->>DB: status failed "Nome já em uso"
    else
      P->>DB: COMMIT
    end
  end
  P->>DB: broadcast
```

## Sources

- `.design/formatos-de-importacao.md` - Key decisions 1, 4 e 5, que esta funcionalidade preserva.
- `.specs/STATE.md` - AD-005 (escopo por usuário) e AD-014 (telemetria).
- [RubyLLM - Configuration](https://rubyllm.com/configuration/) - `default_model`, chaves por provedor, `ollama_api_base`, `request_timeout`, `max_retries`.
- [RubyLLM - Structured Output](https://rubyllm.com/structured-output/) - `with_schema`, `response.parsed`, suporte a schema que varia por modelo.
- [RubyLLM - Error Handling](https://rubyllm.com/error-handling/) - classes de erro e quais são retentadas automaticamente.
