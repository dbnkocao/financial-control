import { test, expect, confirmEmail, fixtureFile } from "../support/fixtures"

test("signs up, imports the XP statement, categorizes an installment and sees it in the due month report", async ({ page }) => {
  await page.goto("/registration/new")
  await page.getByLabel("E-mail").fill("pessoa@example.com")
  await page.getByLabel("Senha", { exact: true }).fill("senha-segura")
  await page.getByLabel("Confirmação da senha").fill("senha-segura")
  await page.getByRole("button", { name: "Criar conta" }).click()
  await confirmEmail(page, "pessoa@example.com")

  await page.getByLabel("Nome").fill("Cartão XP")
  await page.getByLabel("Formato de importação").selectOption({ label: "Cartão XP" })
  await page.getByRole("button", { name: "Salvar" }).click()
  await expect(page.getByRole("status")).toHaveText("Conta criada")

  await page.goto("/imports/new")
  await page.getByLabel("Conta").selectOption({ label: "Cartão XP" })
  await page.getByLabel("Arquivo").setInputFiles(fixtureFile("xp_card.pdf"))
  await page.getByRole("button", { name: "Importar" }).click()
  await expect(page).toHaveURL(/\/imports$/)
  await expect(page.locator("tbody tr").first()).toContainText(/Cartão XP.*Concluído/s)

  await page.goto("/transactions?uncategorized=1")
  const installment = page.getByRole("row", { name: /CURSO EXEMPLO - Parcela 2\/5/ })
  await installment.getByRole("button", { name: "Categorizar" }).click()
  const dialog = page.getByRole("dialog")
  await dialog.getByLabel("Categoria", { exact: true }).selectOption({ label: "Educação" })
  await dialog.getByRole("button", { name: "Salvar" }).click()
  await expect(installment).toHaveCount(0)

  await page.goto("/reports/2026-09")
  await expect(page.locator("tbody tr", { hasText: "Educação" })).toHaveText(/^\s*Educação\s+R\$\s150,00\s*$/)

  await page.goto("/reports/2026-08")
  await expect(page.locator("tbody tr", { hasText: "Transferência" })).toHaveCount(0)
})
