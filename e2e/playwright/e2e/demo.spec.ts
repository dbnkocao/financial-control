import { test, expect, confirmEmail, fixtureFile, caption, pause, screenshot, type Page } from "../support/fixtures"
import { DEMO, installOverlay } from "../support/demo"

// Presentation journey: `npm run demo` records it as a video (see support/demo.ts).
// It also runs in the regular suite, where captions, pauses and screenshots are no-ops.
// The screenshots illustrate docs/tutorial.md.

const similarLabel = "Aplicar às outras transações sem categoria com o mesmo padrão"

// All queued transactions on one page, so "none left" checks cover the whole queue.
const queue = "/transactions?uncategorized=1&per_page=100"

// Categorizes the first queued transaction matching the pattern, creates a rule for it
// and applies it to the other queued transactions with the same pattern.
async function categorizeWithRule(page: Page, pattern: string, category: string, shot?: string) {
  const rows = page.getByRole("row", { name: pattern })
  await rows.first().getByRole("button", { name: "Categorizar" }).click()

  const dialog = page.getByRole("dialog")
  await dialog.getByLabel("Categoria", { exact: true }).selectOption({ label: category })
  await dialog.getByLabel("Padrão", { exact: true }).fill(pattern)
  await dialog.getByLabel("Criar regra").check()
  await dialog.getByLabel(similarLabel).check()
  if (shot) await screenshot(page, shot)
  await dialog.getByRole("button", { name: "Salvar" }).click()
  await expect(page.locator("dialog[open]")).toHaveCount(0)

  // E2E runs jobs inline, so the other transactions are already updated.
  await page.goto(queue)
  await expect(rows).toHaveCount(0)
}

// Regular suite: the account is created by hand with the default Nubank format.
async function importWithExistingAccount(page: Page) {
  await caption(page, "2. Cadastrando a conta corrente com o formato Nubank")
  await page.getByLabel("Nome").fill("Conta Nubank")
  await page.getByLabel("Formato de importação").selectOption({ label: "Conta Nubank" })
  await page.getByRole("button", { name: "Salvar" }).click()
  await expect(page.getByRole("status")).toHaveText("Conta criada")
  await pause(page)

  await page.goto("/imports/new")
  await caption(page, "3. Importando o extrato de maio a outubro (CSV)")
  await page.getByLabel("Conta").selectOption({ label: "Conta Nubank" })
  await page.getByLabel("Arquivo").setInputFiles(fixtureFile("demo_checking.csv"))
  await page.getByRole("button", { name: "Importar" }).click()
  await expect(page.locator("tbody tr").first()).toContainText(/Conta Nubank.*Concluído/s)
}

// Recording only (calls the real AI model): the account and its import format are created from the file.
// The name cannot repeat a default format name, since format names are unique per user.
async function importWithAiAccount(page: Page) {
  await page.goto("/imports/new")
  await caption(page, "2. Criando a conta a partir do extrato, com IA")
  await page.getByLabel("Nome da conta").fill("Nubank Pessoal")
  await page.getByLabel("Arquivo").setInputFiles(fixtureFile("demo_checking.csv"))
  await screenshot(page, "02-importar-com-ia")
  await caption(page, "3. Ao importar, a IA lê o arquivo e propõe o formato de importação")
  await page.getByRole("button", { name: "Importar" }).click()

  // E2E runs the import inline, so the list already shows the final status.
  const row = page.locator("tbody tr").first()
  await expect(row).toContainText(/Concluído|Falhou/, { timeout: 3 * 60_000 })
  if ((await row.innerText()).includes("Falhou")) {
    await row.getByRole("link", { name: "Ver" }).click()
    throw new Error(`AI import failed: ${await page.locator("main").innerText()}`)
  }
  await caption(page, "Extrato importado com o formato proposto pela IA")

  await page.goto("/import_formats")
  await caption(page, "Conta e formato de importação criados pela IA")
  await expect(page.getByRole("row", { name: /Nubank Pessoal/ })).toBeVisible()
  await screenshot(page, "03-formato-criado")
  await pause(page)
}

test.beforeEach(async ({ page }) => {
  if (DEMO) await installOverlay(page)
})

// Smooth-scrolls so the section under the heading fills the screen.
async function scrollToTop(page: Page, heading: string) {
  await page.getByRole("heading", { name: heading }).evaluate((element) => element.scrollIntoView({ behavior: "smooth", block: "start" }))
  if (DEMO) await page.waitForTimeout(800)
}

test("presents the app: sign up, import a statement, split it into categories and see the charts", async ({ page }) => {
  await page.goto("/registration/new")
  await caption(page, "1. Criando uma conta de usuário")
  await page.getByLabel("E-mail").fill("pessoa@example.com")
  await page.getByLabel("Senha", { exact: true }).fill("senha-segura")
  await page.getByLabel("Confirmação da senha").fill("senha-segura")
  await screenshot(page, "01-cadastro")
  await page.getByRole("button", { name: "Criar conta" }).click()
  await confirmEmail(page, "pessoa@example.com")
  // Activation lands on the new account form; wait for it so the next step runs signed in.
  await expect(page.getByLabel("Nome")).toBeVisible()

  if (DEMO) {
    await importWithAiAccount(page)
  } else {
    await importWithExistingAccount(page)
  }

  await page.goto("/transactions")
  await expect(page.locator("#notification_bell [data-notification-count]")).toHaveText("1")
  await caption(page, "O sino avisa quando a importação termina, mesmo em outra tela")
  await page.getByRole("button", { name: "Notificações" }).click()
  const notification = page.getByRole("button", { name: /Importação de .* concluída/ })
  await expect(notification).toBeVisible()
  await screenshot(page, "04-notificacao")
  await pause(page)
  await notification.click()
  await expect(page).toHaveURL(/\/imports\/\d+$/)
  await expect(page.locator("#notification_bell [data-notification-count]")).toHaveCount(0)
  await expect(page.getByText("60 importadas, 0 já existentes")).toBeVisible()
  await screenshot(page, "05-importacao-concluida")
  await caption(page, "Pagamentos de fatura já entram como Transferência pelas regras padrão")

  await page.goto(queue)
  await screenshot(page, "06-fila-sem-categoria")
  await caption(page, "4. Separando as transações em categorias, com uma regra para cada estabelecimento")
  await categorizeWithRule(page, "SUPERMERCADO EXEMPLO", "Mercado", "07-categorizar")
  await categorizeWithRule(page, "UBER EXEMPLO", "Transporte")
  await categorizeWithRule(page, "RESTAURANTE MODELO", "Alimentação fora")
  await categorizeWithRule(page, "STREAMING EXEMPLO", "Assinaturas")
  await categorizeWithRule(page, "CINEMA MODELO", "Lazer")
  await categorizeWithRule(page, "IMOBILIARIA MODELO", "Moradia")
  await categorizeWithRule(page, "EMPRESA EXEMPLO LTDA", "Receita")
  await expect(page.getByText("Tudo categorizado")).toBeVisible()
  await caption(page, "Fila vazia: todas as transações têm categoria")

  await page.goto("/category_rules")
  await caption(page, "As regras criadas categorizam os próximos extratos sozinhas")
  await expect(page.locator("tbody tr")).toHaveCount(11)
  await screenshot(page, "08-regras")
  await pause(page)

  await page.goto("/reports?from=2026-05&to=2026-10")
  await caption(page, "5. Relatório do período em tabela")
  await expect(page.locator("tbody tr", { hasText: "Mercado" })).toContainText(/R\$\s699,45/)
  await screenshot(page, "09-relatorio-tabela")
  await pause(page)

  await page.getByRole("link", { name: "Gráfico" }).click()
  await expect(page.getByRole("heading", { name: "Gasto por categoria no período" })).toBeVisible()
  await expect.poll(() => page.evaluate(() =>
    Array.from(document.querySelectorAll("[data-controller=chart] canvas"))
      .filter((canvas) => (canvas as HTMLCanvasElement).width > 0).length
  )).toBe(2)
  await scrollToTop(page, "Gasto por categoria no período")
  await screenshot(page, "10-grafico-composicao")
  await caption(page, "6. Gasto por categoria no período")

  await scrollToTop(page, "Evolução do gasto por categoria")
  await screenshot(page, "11-grafico-evolucao")
  await caption(page, "Evolução mês a mês de cada categoria")
  await pause(page, 3000)
})
