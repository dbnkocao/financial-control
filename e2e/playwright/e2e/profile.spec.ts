import { test, expect, createUser, signIn, PASSWORD } from "../support/fixtures"

test.describe("Profile", () => {
  test("deletes the user after confirming the email", async ({ page }) => {
    const user = await createUser()
    await signIn(page, user)

    await page.getByRole("link", { name: "Meu perfil" }).click()
    await expect(page.getByRole("heading", { name: "Meu perfil" })).toBeVisible()

    const confirmation = page.getByLabel(/Digite seu e-mail/)
    await confirmation.fill("outro@example.com")
    await page.getByRole("button", { name: "Excluir meu cadastro" }).click()
    await expect(page.getByText("O e-mail digitado não confere.")).toBeVisible()

    await confirmation.fill(user.email_address)
    await page.getByRole("button", { name: "Excluir meu cadastro" }).click()
    await expect(page.getByRole("status")).toHaveText("Seu cadastro e todos os seus dados foram excluídos.")

    await page.getByLabel("E-mail").fill(user.email_address)
    await page.getByLabel("Senha", { exact: true }).fill(PASSWORD)
    await page.getByRole("button", { name: "Entrar" }).click()
    await expect(page.getByText("E-mail ou senha inválidos")).toBeVisible()
  })
})
