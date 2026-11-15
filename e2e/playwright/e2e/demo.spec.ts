import { test, expect, fixtureFile, caption, pause, type Page } from "../support/fixtures"

// Presentation journey: `npm run demo` records it as a video (see support/demo.ts).
// It also runs in the regular suite, where captions and pauses are no-ops.

const similarLabel = "Aplicar às outras transações sem categoria com o mesmo padrão"

const queue = "/transactions?uncategorized=1"

// Categorizes the first queued transaction matching the pattern, creates a rule for it
// and applies it to the other queued transactions with the same pattern.
async function categorizeWithRule(page: Page, pattern: string, category: string) {
  const rows = page.getByRole("row", { name: new RegExp(pattern) })
  await rows.first().getByRole("button", { name: "Categorizar" }).click()

  const dialog = page.getByRole("dialog")
  await dialog.getByLabel("Categoria", { exact: true }).selectOption({ label: category })
  await dialog.getByLabel("Padrão", { exact: true }).fill(pattern)
  await dialog.getByLabel("Criar regra").check()
  await dialog.getByLabel(similarLabel).check()
  await dialog.getByRole("button", { name: "Salvar" }).click()
  await expect(page.locator("dialog[open]")).toHaveCount(0)

  // The other transactions are updated in the background.
  await expect(async () => {
    await page.goto(queue)
    await expect(rows).toHaveCount(0)
  }).toPass()
}

// Smooth-scrolls so the section under the heading fills the screen.
async function scrollToTop(page: Page, heading: string) {
  await page.getByRole("heading", { name: heading }).evaluate((element) => element.scrollIntoView({ behavior: "smooth", block: "start" }))
  await page.waitForTimeout(800)
}

test("presents the app: sign up, import a statement, split it into categories and see the charts", async ({ page }) => {
  await page.goto("/registration/new")
  await caption(page, "1. Criando uma conta de usuário")
  await page.getByLabel("E-mail").fill("pessoa@example.com")
  await page.getByLabel("Senha", { exact: true }).fill("senha-segura")
  await page.getByLabel("Confirmação da senha").fill("senha-segura")
  await page.getByRole("button", { name: "Criar conta" }).click()

  await expect(page.getByLabel("Nome")).toBeVisible()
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
  await expect(page.locator("[data-import-status]")).toHaveAttribute("data-import-status", "completed")
  await expect(page.getByText("60 importadas, 0 já existentes")).toBeVisible()
  await caption(page, "Pagamentos de fatura já entram como Transferência pelas regras padrão")

  await page.goto(queue)
  await caption(page, "4. Separando as transações em categorias, com uma regra para cada estabelecimento")
  await categorizeWithRule(page, "SUPERMERCADO EXEMPLO", "Mercado")
  await categorizeWithRule(page, "UBER EXEMPLO", "Transporte")
  await categorizeWithRule(page, "RESTAURANTE MODELO", "Alimentação fora")
  await categorizeWithRule(page, "STREAMING EXEMPLO", "Assinaturas")
  await categorizeWithRule(page, "CINEMA MODELO", "Lazer")
  await categorizeWithRule(page, "IMOBILIARIA MODELO", "Moradia")
  await categorizeWithRule(page, "EMPRESA EXEMPLO LTDA", "Receita")
  await expect(page.getByRole("row", { name: /Categorizar/ })).toHaveCount(0)
  await caption(page, "Fila vazia: todas as transações têm categoria")

  await page.goto("/category_rules")
  await caption(page, "As regras criadas categorizam os próximos extratos sozinhas")
  await expect(page.locator("tbody tr")).toHaveCount(11)
  await pause(page)

  await page.goto("/reports?from=2026-05&to=2026-10")
  await caption(page, "5. Relatório do período em tabela")
  await expect(page.locator("tbody tr", { hasText: "Mercado" })).toContainText(/R\$\s699,45/)
  await pause(page)

  await page.getByRole("link", { name: "Gráfico" }).click()
  await expect(page.getByRole("heading", { name: "Gasto por categoria no período" })).toBeVisible()
  await expect.poll(() => page.evaluate(() =>
    Array.from(document.querySelectorAll("[data-controller=chart] canvas"))
      .filter((canvas) => (canvas as HTMLCanvasElement).width > 0).length
  )).toBe(2)
  await scrollToTop(page, "Gasto por categoria no período")
  await caption(page, "6. Gasto por categoria no período")

  await scrollToTop(page, "Evolução do gasto por categoria")
  await caption(page, "Evolução mês a mês de cada categoria")
  await pause(page, 3000)
})
