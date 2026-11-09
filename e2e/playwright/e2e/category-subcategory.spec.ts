import { test, expect, createUser, signIn, appFactories } from "../support/fixtures"

test.describe("Subcategory form", () => {
  test("saves a subcategory when a parent is chosen and inherits the parent's kind", async ({ page }) => {
    const user = await createUser()
    await appFactories([ [ "create", "category", { user_id: user.id, name: "Alimentação", kind: "expense" } ] ])
    await signIn(page, user)

    await page.goto("/categories/new")
    await page.getByLabel("Nome").fill("Mercado")
    await page.getByLabel("Categoria-mãe").selectOption({ label: "Alimentação" })

    await expect(page.getByLabel("Tipo", { exact: true })).toBeHidden()
    await page.getByRole("button", { name: "Salvar" }).click()

    await expect(page).toHaveURL(/\/categories$/)
    await expect(page.getByRole("row", { name: /Mercado\s+Despesa/ })).toBeVisible()

    await page.getByRole("row", { name: /Mercado/ }).getByRole("link", { name: "Editar" }).click()
    await expect(page.getByLabel("Categoria-mãe").locator("option:checked")).toHaveText("Alimentação")
  })

  test("shows the kind field again when the parent is cleared", async ({ page }) => {
    const user = await createUser()
    await appFactories([ [ "create", "category", { user_id: user.id, name: "Alimentação" } ] ])
    await signIn(page, user)

    await page.goto("/categories/new")
    await page.getByLabel("Categoria-mãe").selectOption({ label: "Alimentação" })
    await expect(page.getByLabel("Tipo", { exact: true })).toBeHidden()

    await page.getByLabel("Categoria-mãe").selectOption("")
    await expect(page.getByLabel("Tipo", { exact: true })).toBeVisible()
    await expect(page.getByLabel("Tipo", { exact: true })).toBeEnabled()
  })
})
