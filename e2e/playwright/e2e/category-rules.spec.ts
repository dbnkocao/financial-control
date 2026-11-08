import { test, expect, signInToScenario, answerNextConfirm } from "../support/fixtures"

test.describe("Category rules", () => {
  test.beforeEach(async ({ page }) => {
    await signInToScenario(page, "category_rules/list")
    await page.goto("/category_rules")
  })

  test("lists the rules and edits one", async ({ page }) => {
    await expect(page.getByRole("row", { name: /^IFOOD\s+Lazer/ })).toBeVisible()
    await expect(page.getByRole("row", { name: /^UBER\s+Transporte/ })).toBeVisible()

    await page.getByRole("row", { name: /^UBER/ }).getByRole("link", { name: "Editar" }).click()
    await page.getByLabel("Padrão").fill("UBER TRIP")
    await page.getByLabel("Categoria").selectOption({ label: "Lazer" })
    await page.getByRole("button", { name: "Salvar" }).click()

    await expect(page.getByRole("status")).toHaveText("Regra atualizada")
    await expect(page.getByRole("row", { name: /^UBER TRIP\s+Lazer/ })).toBeVisible()
  })

  test("keeps the form with the error when the pattern is taken", async ({ page }) => {
    await page.getByRole("row", { name: /^UBER/ }).getByRole("link", { name: "Editar" }).click()
    await page.getByLabel("Padrão").fill("ifood")
    await page.getByRole("button", { name: "Salvar" }).click()

    await expect(page.getByRole("heading", { name: "Editar regra" })).toBeVisible()
    await expect(page.locator("#pattern_error")).toHaveText("Padrão já está em uso")
  })

  test("deletes a rule after the confirmation", async ({ page }) => {
    const row = page.getByRole("row", { name: /^UBER/ })

    answerNextConfirm(page, false)
    await row.getByRole("button", { name: "Apagar" }).click()
    await expect(row).toBeVisible()

    const confirmed = answerNextConfirm(page, true)
    await row.getByRole("button", { name: "Apagar" }).click()
    expect(await confirmed).toBe("Apagar a regra 'UBER'? As transações já categorizadas continuam como estão.")
    await expect(page.getByRole("status")).toHaveText("Regra apagada")
    await expect(row).toHaveCount(0)
    await expect(page.getByRole("row", { name: /^IFOOD/ })).toBeVisible()
  })

  test("links to the uncategorized queue", async ({ page }) => {
    await page.getByRole("link", { name: "Sem categoria" }).click()
    await expect(page).toHaveURL(/\/transactions\?uncategorized=1$/)
    await expect(page.getByRole("heading", { name: "Sem categoria" })).toBeVisible()
  })
})
