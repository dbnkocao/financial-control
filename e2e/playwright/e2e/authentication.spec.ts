import { test, expect, app, confirmEmail, createUser, signIn, type Email } from "../support/fixtures"

test.describe("Authentication", () => {
  test("signs in with the right password and rejects a wrong one", async ({ page }) => {
    const user = await createUser()

    await page.goto("/session/new")
    await page.getByLabel("E-mail").fill(user.email_address)
    await page.getByLabel("Senha", { exact: true }).fill("senha-errada")
    await page.getByRole("button", { name: "Entrar" }).click()
    await expect(page.getByRole("alert")).toHaveText("E-mail ou senha inválidos")
    await expect(page.getByLabel("E-mail")).toHaveValue(user.email_address)

    await signIn(page, user)
  })

  test("signs out and asks to sign in again on a protected page", async ({ page }) => {
    await signIn(page, await createUser())

    await page.getByRole("button", { name: "Sair" }).click()
    await expect(page).toHaveURL(/\/session\/new$/)

    await page.goto("/accounts")
    await expect(page).toHaveURL(/\/session\/new$/)
    await expect(page.getByRole("button", { name: "Entrar" })).toBeVisible()
  })

  test("links between sign in, sign up and password reset", async ({ page }) => {
    await page.goto("/session/new")
    await page.getByRole("link", { name: "Criar conta" }).click()
    await expect(page).toHaveURL(/\/registration\/new$/)
    await page.getByRole("link", { name: "Já tenho conta" }).click()
    await page.getByRole("link", { name: "Esqueceu a senha?" }).click()
    await expect(page).toHaveURL(/\/passwords\/new$/)
    await page.getByRole("link", { name: "Voltar para o login" }).click()
    await expect(page).toHaveURL(/\/session\/new$/)
  })

  test("activates the account through the e-mailed link before signing in", async ({ page }) => {
    await page.goto("/registration/new")
    await page.getByLabel("E-mail").fill("pessoa@example.com")
    await page.getByLabel("Senha", { exact: true }).fill("senha-segura")
    await page.getByLabel("Confirmação da senha").fill("senha-segura")
    await page.getByRole("button", { name: "Criar conta" }).click()
    await expect(page.getByRole("status")).toHaveText("Enviamos um link para pessoa@example.com. Confirme o e-mail para ativar sua conta.")

    await page.getByLabel("E-mail").fill("pessoa@example.com")
    await page.getByLabel("Senha", { exact: true }).fill("senha-segura")
    await page.getByRole("button", { name: "Entrar" }).click()
    await expect(page.getByRole("alert")).toHaveText("Confirme seu e-mail para entrar. Não recebeu o link? Peça um novo abaixo.")

    await page.getByRole("link", { name: "Reenviar e-mail de confirmação" }).click()
    await expect(page.getByLabel("E-mail")).toHaveValue("pessoa@example.com")
    await page.getByRole("button", { name: "Reenviar link" }).click()
    await expect(page.getByRole("status")).toHaveText("Se o e-mail estiver aguardando confirmação, você receberá um novo link")

    await confirmEmail(page, "pessoa@example.com")
    await expect(page).toHaveURL(/\/accounts\/new$/)
    await expect(page.locator("[data-component=sidebar]")).toBeAttached()
  })

  test("rejects an invalid activation link", async ({ page }) => {
    await page.goto("/email_confirmations/token-invalido/edit")

    await expect(page).toHaveURL(/\/email_confirmations\/new$/)
    await expect(page.getByRole("alert")).toHaveText("Link de confirmação inválido ou expirado")
  })

  test("reveals and hides each password while signing up", async ({ page }) => {
    await page.goto("/registration/new")
    const password = page.getByLabel("Senha", { exact: true })
    const confirmation = page.getByLabel("Confirmação da senha")
    await password.fill("senha-segura")
    await confirmation.fill("senha-segura")
    await expect(password).toHaveAttribute("type", "password")

    await page.getByRole("button", { name: "Mostrar senha" }).first().click()
    await expect(password).toHaveAttribute("type", "text")
    await expect(password).toHaveValue("senha-segura")
    await expect(confirmation).toHaveAttribute("type", "password")

    await page.getByRole("button", { name: "Ocultar senha" }).click()
    await expect(password).toHaveAttribute("type", "password")
    await expect(page.getByRole("button", { name: "Mostrar senha" })).toHaveCount(2)
  })

  test("shows the error when the sign up confirmation does not match", async ({ page }) => {
    await page.goto("/registration/new")
    await page.getByLabel("E-mail").fill("pessoa@example.com")
    await page.getByLabel("Senha", { exact: true }).fill("senha-segura")
    await page.getByLabel("Confirmação da senha").fill("outra-senha")
    await page.getByRole("button", { name: "Criar conta" }).click()

    await expect(page.locator("#password_confirmation_error")).toContainText("não é igual a Senha")
    await expect(page.locator("[data-component=sidebar]")).toHaveCount(0)
  })

  test("resets the password through the e-mailed link", async ({ page }) => {
    const user = await createUser()

    await page.goto("/passwords/new")
    await page.getByLabel("E-mail").fill(user.email_address)
    await page.getByRole("button", { name: "Enviar instruções" }).click()
    await expect(page.getByRole("status")).toHaveText("Se o e-mail estiver cadastrado, você receberá as instruções")

    const email = await app<Email>("last_email")
    expect(email.to).toEqual([ user.email_address ])
    const link = email.text.match(/https?:\/\/\S+\/passwords\/\S+\/edit/)
    expect(link).not.toBeNull()
    const path = new URL(link![0]).pathname

    await page.goto(path)
    await page.getByLabel("Nova senha", { exact: true }).fill("nova-senha-1")
    await page.getByLabel("Confirmação da nova senha").fill("outra-senha")
    await page.getByRole("button", { name: "Salvar" }).click()
    await expect(page.getByRole("alert")).toHaveText("Confirmação da senha não é igual a Senha")

    await page.getByLabel("Nova senha", { exact: true }).fill("nova-senha-1")
    await page.getByLabel("Confirmação da nova senha").fill("nova-senha-1")
    await page.getByRole("button", { name: "Salvar" }).click()
    await expect(page.getByRole("status")).toHaveText("Senha redefinida")

    await signIn(page, user, "nova-senha-1")
  })

  test("rejects an invalid reset link", async ({ page }) => {
    await page.goto("/passwords/token-invalido/edit")

    await expect(page).toHaveURL(/\/passwords\/new$/)
    await expect(page.getByRole("alert")).toHaveText("Link de redefinição inválido ou expirado")
  })
})
