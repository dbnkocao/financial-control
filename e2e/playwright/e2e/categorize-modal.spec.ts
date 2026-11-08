import { test, expect, signInToScenario, type Page } from "../support/fixtures"

const similarLabel = "Aplicar às outras transações sem categoria com o mesmo padrão"

function row(page: Page, description: string) {
  return page.getByRole("row", { name: new RegExp(description) })
}

async function openModalFor(page: Page, description: string) {
  await row(page, description).getByRole("button", { name: "Categorizar" }).click()
  return page.getByRole("dialog")
}

test.describe("Categorize modal", () => {
  test("opens prefilled, categorizes with a rule and bulk apply, closes and removes the row from the queue", async ({ page }) => {
    await signInToScenario(page, "categorize_modal/bulk_apply")

    await page.goto("/transactions?category_id=none")
    const dialog = await openModalFor(page, "UBER TRIP 01")

    await expect(dialog.getByLabel("Padrão", { exact: true })).toHaveValue("UBER TRIP 01")
    await expect(dialog.getByLabel("Criar regra")).not.toBeChecked()
    await expect(dialog.getByLabel(similarLabel)).not.toBeChecked()
    await dialog.getByLabel("Categoria", { exact: true }).selectOption({ label: "Transporte" })
    await dialog.getByLabel("Padrão", { exact: true }).fill("UBER TRIP")
    await dialog.getByLabel("Criar regra").check()
    await dialog.getByLabel(similarLabel).check()
    await dialog.getByRole("button", { name: "Salvar" }).click()

    await expect(page.locator("dialog[open]")).toHaveCount(0)
    await expect(row(page, "UBER TRIP 01")).toHaveCount(0)
    await expect(page.getByRole("status")).toHaveText("Transação categorizada. As demais estão sendo atualizadas em segundo plano.")

    await page.goto("/category_rules")
    await expect(page.locator("tbody tr")).toHaveCount(1)
    await expect(page.getByRole("row", { name: /UBER TRIP\s+Transporte/ })).toBeVisible()

    await page.goto("/transactions")
    await expect(row(page, "UBER TRIP 01")).toContainText("Transporte")
    await expect(row(page, "UBER TRIP 02")).toContainText("Transporte")
    await expect(row(page, "PADARIA")).not.toContainText("Transporte")
  })

  test("keeps the modal open and shows the error when the rule already exists", async ({ page }) => {
    await signInToScenario(page, "categorize_modal/duplicate_rule")

    await page.goto("/transactions?category_id=none")
    const dialog = await openModalFor(page, "UBER TRIP 01")

    await dialog.getByLabel("Categoria", { exact: true }).selectOption({ label: "Transporte" })
    await dialog.getByLabel("Padrão", { exact: true }).fill("UBER TRIP")
    await dialog.getByLabel("Criar regra").check()
    await dialog.getByRole("button", { name: "Salvar" }).click()

    await expect(dialog).toContainText("Padrão já está em uso")
    await expect(page.locator("dialog[open]")).toHaveCount(1)
    await expect(row(page, "UBER TRIP 01")).toHaveCount(1)
  })

  test("preselects the current category and updates the row outside the queue", async ({ page }) => {
    await signInToScenario(page, "categorize_modal/recategorize")

    await page.goto("/transactions")
    const dialog = await openModalFor(page, "UBER TRIP 01")

    const category = dialog.getByLabel("Categoria", { exact: true })
    await expect(category.locator("option:checked")).toHaveText("Transporte")
    await category.selectOption({ label: "Lazer" })
    await dialog.getByRole("button", { name: "Salvar" }).click()

    await expect(page.locator("dialog[open]")).toHaveCount(0)
    await expect(row(page, "UBER TRIP 01")).toContainText("Lazer")
  })
})
