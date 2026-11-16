# Tutorial: do extrato ao gráfico

Este passo a passo cria uma conta, importa um extrato de conta corrente, separa as transações em categorias e mostra os relatórios. É o mesmo roteiro do [vídeo de apresentação](demo/apresentacao.webm).

O extrato usado é [`spec/fixtures/files/demo_checking.csv`](../spec/fixtures/files/demo_checking.csv): 60 transações de maio a outubro de 2026, no formato do extrato da conta Nubank.

## 1. Crie seu usuário

Em **Criar conta**, informe e-mail, senha e confirmação da senha.

![Formulário de cadastro](tutorial/01-cadastro.png)

O cadastro já cria as categorias padrão (Mercado, Transporte, Moradia...), os formatos de importação de exemplo (Conta Nubank, Cartão Nubank, Cartão XP) e as regras que marcam pagamentos de fatura como Transferência.

## 2. Importe o extrato criando a conta com IA

Em **Importações → Importar arquivo**, informe o **Nome da conta** e escolha o arquivo. A conta e o formato de importação são criados a partir do arquivo.

![Importar arquivo com nova conta pela IA](tutorial/02-importar-com-ia.png)

A IA lê o arquivo, propõe o formato (colunas, formato da data e do valor, sinal) e o sistema só aceita a proposta se ela ler o arquivo sem erro. Depois disso, o formato aparece em **Formatos**, junto com os formatos padrão, e pode ser editado como qualquer outro.

![Formato criado pela IA na lista de formatos](tutorial/03-formato-criado.png)

> A opção **Nova conta com IA** só aparece quando o servidor tem um modelo configurado (`IMPORT_FORMAT_AI_MODEL` e a chave do provedor). Sem ela, cadastre a conta em **Contas → Nova conta**, escolha o formato **Conta Nubank** e importe o arquivo escolhendo essa conta.

## 3. Acompanhe a importação pelo sino

A importação roda em segundo plano. Você pode navegar pelo app enquanto isso: quando ela termina, o sino no topo mostra um aviso.

![Notificação de importação concluída no sino](tutorial/04-notificacao.png)

Clique na notificação para abrir a importação e ver quantas transações entraram e quantas já existiam (o mesmo arquivo importado de novo não duplica transações).

![Importação concluída com 60 transações](tutorial/05-importacao-concluida.png)

## 4. Separe as transações em categorias

Em **Transações**, o filtro **Sem categoria** mostra a fila do que falta categorizar. Os pagamentos de fatura já saíram da fila, pela regra padrão.

![Fila de transações sem categoria](tutorial/06-fila-sem-categoria.png)

Clique no ícone de etiqueta de uma transação para abrir **Categorizar transação**:

1. Escolha a **Categoria**.
2. Ajuste o **Padrão**, o trecho da descrição que identifica o estabelecimento (por exemplo `SUPERMERCADO EXEMPLO`).
3. Marque **Criar regra** para que as próximas importações já cheguem categorizadas.
4. Marque **Aplicar às outras transações sem categoria com o mesmo padrão** para categorizar de uma vez as compras repetidas.

![Modal de categorização com regra](tutorial/07-categorizar.png)

Repita para cada estabelecimento até a fila esvaziar. No exemplo, são 7: Mercado, Transporte, Alimentação fora, Assinaturas, Lazer, Moradia e Receita.

As regras ficam em **Regras**, onde podem ser editadas ou apagadas.

![Lista de regras de categorização](tutorial/08-regras.png)

## 5. Veja o relatório do período

Em **Relatórios**, escolha o período em **De** e **Até**. O modo **Tabela** mostra o gasto de cada categoria mês a mês, com o total do período.

![Relatório em tabela de maio a outubro](tutorial/09-relatorio-tabela.png)

## 6. Veja os gráficos

No modo **Gráfico**, a pizza mostra quanto cada categoria pesa no gasto do período. Passe o mouse numa fatia para ver o valor e as subcategorias.

![Gráfico de gasto por categoria no período](tutorial/10-grafico-composicao.png)

Abaixo, o gráfico de evolução mostra o gasto de cada categoria mês a mês.

![Gráfico de evolução do gasto por categoria](tutorial/11-grafico-evolucao.png)

## Como regenerar o vídeo e as imagens

O vídeo e as imagens saem do teste Playwright [`e2e/playwright/e2e/demo.spec.ts`](../e2e/playwright/e2e/demo.spec.ts):

```bash
cd e2e && npm run demo
```

Quando o teste passa, o comando atualiza o vídeo em `docs/demo/apresentacao.webm` e as imagens em `docs/tutorial/`; se falhar, os dois ficam como estavam. Ele lê o modelo de IA e a chave do provedor do `.env` da raiz (ou do ambiente) e chama o modelo de verdade; sem modelo configurado, para logo com uma mensagem. Na suíte normal (`npm test`), o mesmo teste roda sem IA, cadastrando a conta à mão, e não grava nada.
