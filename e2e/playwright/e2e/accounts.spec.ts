import { test, expect, createUser, signIn, appFactories, answerNextConfirm } from "../support/fixtures"

test.describe("Accounts", () => {
  test.beforeEach(async ({ page }) => {
    const user = await createUser()
    await appFactories([ [ "create", "import_format", "cartao_xp", { user_id: user.id } ] ])
    await signIn(page, user)
  })

  test("creates, renames and deletes an account", async ({ page }) => {
    await page.goto("/accounts")
    await expect(page.getByText("Nenhuma conta cadastrada")).toBeVisible()
    await page.getByRole("link", { name: "Nova conta" }).click()

    await page.getByLabel("Nome").fill("Cartão pessoal")
    await page.getByLabel("Formato de importação").selectOption({ label: "Cartão XP" })
    await page.getByRole("button", { name: "Salvar" }).click()
    await expect(page.getByRole("status")).toHaveText("Conta criada")
    await expect(page.getByRole("row", { name: /Cartão pessoal\s+Cartão XP/ })).toBeVisible()

    await page.getByRole("row", { name: /Cartão pessoal/ }).getByRole("link", { name: "Editar" }).click()
    await expect(page.getByLabel("Formato de importação")).toHaveCount(0)
    await page.getByLabel("Nome").fill("Cartão principal")
    await page.getByRole("button", { name: "Salvar" }).click()
    await expect(page.getByRole("status")).toHaveText("Conta atualizada")
    const row = page.getByRole("row", { name: /Cartão principal/ })
    await expect(row).toBeVisible()

    const dismissed = answerNextConfirm(page, false)
    await row.getByRole("button", { name: "Apagar" }).click()
    expect(await dismissed).toBe("Apagar a conta Cartão principal e todas as transações dela?")
    await expect(row).toBeVisible()

    answerNextConfirm(page, true)
    await row.getByRole("button", { name: "Apagar" }).click()
    await expect(page.getByRole("status")).toHaveText("Conta apagada")
    await expect(page.getByText("Nenhuma conta cadastrada")).toBeVisible()
  })

  test("keeps the form with the error when the name is taken", async ({ page }) => {
    for (const _ of [ 1, 2 ]) {
      await page.goto("/accounts/new")
      await page.getByLabel("Nome").fill("Cartão pessoal")
      await page.getByLabel("Formato de importação").selectOption({ label: "Cartão XP" })
      await page.getByRole("button", { name: "Salvar" }).click()
    }

    await expect(page.getByRole("heading", { name: "Nova conta" })).toBeVisible()
    await expect(page.locator("#name_error")).toHaveText("Nome já está em uso")
    await page.getByRole("link", { name: "Voltar" }).click()
    await expect(page.getByRole("row", { name: /Cartão pessoal/ })).toHaveCount(1)
  })
})
