import { test, expect, signInToScenario } from "../support/fixtures"

test("opens the Categorias panel, filters by a parent and keeps it checked", async ({ page }) => {
  const { groceries_id } = await signInToScenario<{ email_address: string, groceries_id: number }>(page, "reports/filter")

  await page.goto("/reports?from=2026-08&to=2026-08")
  await expect(page.getByLabel("Mercado")).toBeHidden()

  const filter = page.locator("form[action='/reports']")
  await filter.getByRole("button", { name: "Categorias" }).click()
  await filter.getByLabel("Mercado").check()
  await filter.getByRole("button", { name: "Filtrar" }).click()

  await expect(page).toHaveURL(new RegExp(`category_ids%5B%5D=${groceries_id}`))
  await expect(page.locator("tbody tr > :first-child")).toHaveText([ "Mercado", "— Hortifruti", "Total" ])
  await expect(page.locator("tbody tr").last().locator("td").last()).toHaveText(/R\$\s12,00/)

  await filter.getByRole("button", { name: "Categorias" }).click()
  await expect(filter.getByLabel("Mercado")).toBeChecked()
  await expect(filter.getByLabel("Transporte")).not.toBeChecked()
})
