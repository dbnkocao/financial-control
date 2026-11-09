import { test, expect, createUser, signIn } from "../support/fixtures"

test.describe("Sidebar navigation on a phone", () => {
  test.use({ viewport: { width: 390, height: 844 } })

  test("opens and closes the off-canvas sidebar", async ({ page }) => {
    await signIn(page, await createUser())

    await page.goto("/accounts")
    const backdrop = page.locator("[data-disclosure-target='backdrop']")
    await expect(backdrop).toBeHidden()

    await page.getByRole("button", { name: "Abrir menu" }).click()
    await expect(backdrop).toBeVisible()

    await backdrop.click()
    await expect(backdrop).toBeHidden()
  })
})

test("opens every section from the sidebar and marks it as current", async ({ page }) => {
  await signIn(page, await createUser())
  const sidebar = page.getByRole("navigation", { name: "Principal" })

  for (const [ link, path, heading ] of [
    [ "Transações", /\/transactions$/, "Transações" ],
    [ "Importações", /\/imports$/, "Importações" ],
    [ "Contas", /\/accounts$/, "Contas" ],
    [ "Categorias", /\/categories$/, "Categorias" ],
    [ "Regras", /\/category_rules$/, "Regras" ],
    [ "Formatos", /\/import_formats$/, "Formatos de importação" ],
    [ "Relatórios", /\/reports$/, "Relatórios" ]
  ] as const) {
    await sidebar.getByRole("link", { name: link }).click()
    await expect(page).toHaveURL(path)
    await expect(page.getByRole("heading", { level: 1 })).toHaveText(heading)
    await expect(sidebar.getByRole("link", { name: link })).toHaveAttribute("aria-current", "page")
  }
})
