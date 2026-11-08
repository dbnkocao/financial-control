import { test, expect, createUser, signIn, signInToScenario } from "../support/fixtures"

test.describe("Reports", () => {
  test.describe("with transactions", () => {
    test.beforeEach(async ({ page }) => {
      await signInToScenario(page, "reports/monthly")
    })

    test("opens the latest month with data from the root", async ({ page }) => {
      await page.goto("/")
      await expect(page).toHaveURL(/\/reports\/2026-08$/)
      await expect(page.getByRole("heading", { name: "Relatório de 08/2026" })).toBeVisible()
      await expect(page.locator("tbody tr").last()).toHaveText(/Total\s+R\$\s20,00/)
    })

    test("links the uncategorized warning to the queue of that month", async ({ page }) => {
      await page.goto("/reports/2026-08")
      await page.getByRole("link", { name: "1 transação sem categoria" }).click()

      await expect(page).toHaveURL(/uncategorized=1/)
      await expect(page).toHaveURL(/month=2026-08/)
      await expect(page.locator("tbody tr td:nth-child(2)")).toHaveText([ "LOJA NOVA" ])
    })

    test("links a category to its transactions of the month", async ({ page }) => {
      await page.goto("/reports/2026-08")
      await page.getByRole("link", { name: "Transporte" }).click()

      await expect(page).toHaveURL(/month=2026-08/)
      await expect(page.locator("tbody tr td:nth-child(2)")).toHaveText([ "UBER AGOSTO" ])
    })

    test("filters the period and opens a month from the table header", async ({ page }) => {
      await page.goto("/reports")
      await page.getByLabel("De", { exact: true }).fill("2026-07")
      await page.getByLabel("Até", { exact: true }).fill("2026-07")
      await page.getByRole("button", { name: "Filtrar" }).click()

      await expect(page).toHaveURL(/from=2026-07/)
      await expect(page.locator("thead th")).toHaveText([ "Categoria", "07/2026", "Total" ])
      await expect(page.getByRole("row", { name: /Transporte/ })).toContainText(/R\$\s4,00/)

      await page.getByRole("link", { name: "Limpar filtros" }).click()
      await expect(page).toHaveURL(/\/reports\?view=table$/)

      await page.goto("/reports?from=2026-07&to=2026-08")
      await page.getByRole("link", { name: "08/2026" }).click()
      await expect(page).toHaveURL(/\/reports\/2026-08$/)
    })

    test("shows the empty states of a month and a period without spending", async ({ page }) => {
      await page.goto("/reports/2026-01")
      await expect(page.getByText("Nenhuma transação neste mês")).toBeVisible()

      await page.goto("/reports?from=2025-01&to=2025-02")
      await expect(page.getByText("Nenhum gasto no período")).toBeVisible()
    })
  })

  test("asks for an import before showing reports", async ({ page }) => {
    await signIn(page, await createUser())

    await page.goto("/reports")
    await expect(page.getByText("Nenhuma transação importada")).toBeVisible()
    await page.getByRole("link", { name: "Importar arquivo" }).click()
    await expect(page).toHaveURL(/\/imports\/new$/)
  })
})
