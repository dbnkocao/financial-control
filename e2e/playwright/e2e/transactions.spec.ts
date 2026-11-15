import { test, expect, createUser, signIn, signInToScenario, answerNextConfirm, type Page } from "../support/fixtures"

function descriptions(page: Page) {
  return page.locator("tbody tr td:nth-child(2)")
}

// The categorize modal has its own Categoria field, so stay inside the filter form.
function filterForm(page: Page) {
  return page.locator("form[method=get]", { has: page.getByLabel("Por página") })
}

function param(page: Page, name: string) {
  return expect.poll(() => new URL(page.url()).searchParams.get(name))
}

// Each field submits the form on its own, so wait for its value to reach the URL before the next one.
async function filter(page: Page, fields: { category?: string, account?: string, description?: string, from?: string, to?: string }) {
  await page.goto("/transactions")
  const form = filterForm(page)
  if (fields.category) {
    await form.getByLabel("Categoria", { exact: true }).selectOption({ label: fields.category })
    await param(page, "category_id").toBeTruthy()
  }
  if (fields.account) {
    await form.getByLabel("Conta", { exact: true }).selectOption({ label: fields.account })
    await param(page, "account_id").toBeTruthy()
  }
  if (fields.description) {
    await form.getByLabel("Descrição").fill(fields.description)
    await param(page, "description").toBe(fields.description)
  }
  if (fields.from) {
    await form.getByLabel("De", { exact: true }).fill(fields.from)
    await param(page, "from").toBe(fields.from)
  }
  if (fields.to) {
    await form.getByLabel("Até", { exact: true }).fill(fields.to)
    await param(page, "to").toBe(fields.to)
  }
}

test.describe("Transactions", () => {
  test.describe("filters", () => {
    test.beforeEach(async ({ page }) => {
      await signInToScenario(page, "transactions/filters")
    })

    test("by category, including its subcategories", async ({ page }) => {
      await filter(page, { category: "Alimentação" })
      await expect(descriptions(page)).toHaveText([ "SUPERMERCADO", "PADARIA" ])
    })

    test("by the uncategorized queue", async ({ page }) => {
      await filter(page, { category: "Sem categoria" })
      await expect(page.getByRole("heading", { name: "Sem categoria" })).toBeVisible()
      await expect(descriptions(page)).toHaveText([ "LOJA NOVA" ])
    })

    test("by account", async ({ page }) => {
      await filter(page, { account: "Cartão" })
      await expect(descriptions(page)).toHaveText([ "LOJA NOVA", "UBER TRIP" ])
    })

    test("by description, ignoring case and accents", async ({ page }) => {
      await filter(page, { description: "uber" })
      await expect(descriptions(page)).toHaveText([ "UBER TRIP" ])
    })

    test("by date range", async ({ page }) => {
      await filter(page, { from: "2026-08-05", to: "2026-08-31" })
      await expect(descriptions(page)).toHaveText([ "UBER TRIP", "SUPERMERCADO" ])
    })

    test("filters while typing the description and keeps the field focused", async ({ page }) => {
      await page.goto("/transactions")
      const description = filterForm(page).getByLabel("Descrição")
      await description.pressSequentially("uber", { delay: 50 })

      await expect(page).toHaveURL(/description=uber/)
      await expect(descriptions(page)).toHaveText([ "UBER TRIP" ])
      await expect(description).toBeFocused()
      await expect(description).toHaveValue("uber")
      await expect(filterForm(page).getByRole("button")).toHaveCount(0)
    })

    test("shows the empty state and clears the filters", async ({ page }) => {
      await filter(page, { description: "nada parecido" })
      const emptyState = page.locator("[data-component=empty-state]")
      await expect(emptyState).toContainText("Nenhuma transação encontrada para os filtros")

      await emptyState.getByRole("link", { name: "Limpar filtros" }).click()
      await expect(page).toHaveURL(/\/transactions$/)
      await expect(descriptions(page)).toHaveCount(4)
    })
  })

  test("paginates and changes the page size", async ({ page }) => {
    await signInToScenario(page, "transactions/many")

    await page.goto("/transactions")
    await expect(page.locator("tbody tr")).toHaveCount(20)
    await page.getByRole("link", { name: "Próxima →" }).click()
    await expect(page.locator("tbody tr")).toHaveCount(5)
    await page.getByRole("link", { name: "← Anterior" }).click()
    await expect(page.locator("tbody tr")).toHaveCount(20)

    await page.getByLabel("Por página").selectOption("50")
    await expect(page).toHaveURL(/per_page=50/)
    await expect(page.locator("tbody tr")).toHaveCount(25)
    await expect(page.getByRole("link", { name: "Próxima →" })).toHaveCount(0)
  })

  test("deletes a transaction after confirming, keeping the filters", async ({ page }) => {
    await signInToScenario(page, "transactions/filters")

    await page.goto("/transactions?description=a")
    const row = page.getByRole("row", { name: /PADARIA/ })

    const dismissed = answerNextConfirm(page, false)
    await row.getByRole("button", { name: "Apagar" }).click()
    expect(await dismissed).toBe("Apagar a transação PADARIA?")
    await expect(row).toBeVisible()

    answerNextConfirm(page, true)
    await row.getByRole("button", { name: "Apagar" }).click()
    await expect(page.getByRole("status")).toHaveText("Transação apagada")
    await expect(page).toHaveURL(/description=a/)
    await expect(row).toHaveCount(0)
    await expect(descriptions(page)).toHaveText([ "LOJA NOVA", "SUPERMERCADO" ])
  })

  test("closes the categorize modal without saving on Cancelar", async ({ page }) => {
    await signInToScenario(page, "transactions/one_uncategorized")

    await page.goto("/transactions?uncategorized=1")
    const row = page.getByRole("row", { name: /UBER TRIP/ })
    await row.getByRole("button", { name: "Categorizar" }).click()
    const dialog = page.getByRole("dialog")
    await expect(dialog).toContainText("UBER TRIP")
    await dialog.getByLabel("Categoria", { exact: true }).selectOption({ label: "Transporte" })
    await dialog.getByRole("button", { name: "Cancelar" }).click()

    await expect(page.locator("dialog[open]")).toHaveCount(0)
    await page.reload()
    await expect(row).toBeVisible()
    await expect(row).not.toContainText("Transporte")
  })

  test("shows that everything is categorized", async ({ page }) => {
    await signInToScenario(page, "transactions/all_categorized")

    await page.goto("/transactions?uncategorized=1")
    await expect(page.getByText("Tudo categorizado")).toBeVisible()
    await page.getByRole("link", { name: "Ver relatório" }).click()
    await expect(page).toHaveURL(/\/reports\/\d{4}-\d{2}$/)
  })

  test("points to the import when there are no transactions", async ({ page }) => {
    await signIn(page, await createUser())

    await page.goto("/transactions")
    await expect(page.getByText("Nenhuma transação encontrada", { exact: true })).toBeVisible()
    await page.locator("[data-component=empty-state]").getByRole("link", { name: "Importar arquivo" }).click()
    await expect(page).toHaveURL(/\/imports\/new$/)
  })
})
