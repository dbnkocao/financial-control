import { test, expect, appScenario, createUser, signIn, signInToScenario, answerNextConfirm, fixtureFile, type Page } from "../support/fixtures"

async function importFile(page: Page, account: string, file: string) {
  await page.goto("/imports/new")
  await page.getByLabel("Conta").selectOption({ label: account })
  await page.getByLabel("Arquivo", { exact: true }).setInputFiles(fixtureFile(file))
  await page.getByRole("button", { name: "Importar" }).click()
}

test.describe("Imports", () => {
  test("asks for an account before importing", async ({ page }) => {
    await signIn(page, await createUser())

    await page.goto("/imports")
    await expect(page.getByText("Nenhuma importação")).toBeVisible()
    await page.getByRole("link", { name: "Importar arquivo" }).click()
    await expect(page.getByText("Cadastre uma conta antes de importar")).toBeVisible()
    await page.getByRole("link", { name: "Nova conta" }).click()
    await expect(page).toHaveURL(/\/accounts\/new$/)
  })

  test("offers no AI option without a configured model", async ({ page }) => {
    await signInToScenario(page, "imports/accounts")

    await page.goto("/imports/new")
    await expect(page.getByLabel("Conta", { exact: true })).toBeVisible()
    await expect(page.getByLabel("Origem")).toHaveCount(0)
    await expect(page.getByLabel("Nome da conta")).toHaveCount(0)
    await expect(page.getByText("Nova conta com IA")).toHaveCount(0)
  })

  test("imports a checking statement, skips it on the second import and deletes it", async ({ page }) => {
    await signInToScenario(page, "imports/accounts")

    const rows = page.locator("tbody tr")

    await importFile(page, "Conta Nubank", "nubank_checking.csv")
    await expect(page).toHaveURL(/\/imports$/)
    await expect(page.getByRole("status")).toHaveText("Importação recebida. Ela será processada em segundo plano.")
    await expect(rows.first()).toContainText(/Conta Nubank.*Concluído\s+3\s+1/s)

    await importFile(page, "Conta Nubank", "nubank_checking.csv")
    await expect(page).toHaveURL(/\/imports$/)
    await expect(rows).toHaveCount(2)
    await expect(rows.first()).toContainText(/Conta Nubank.*Concluído\s+0\s+4/s)

    await rows.last().getByRole("link", { name: "Ver" }).click()
    await expect(page.getByText("3 importadas, 1 já existentes")).toBeVisible()

    await page.goto("/imports")
    const confirmed = answerNextConfirm(page, true)
    await rows.last().getByRole("button", { name: "Apagar" }).click()
    expect(await confirmed).toBe("Apagar esta importação e as transações dela?")
    await expect(page.getByRole("status")).toHaveText("Importação apagada")
    await expect(rows).toHaveCount(1)

    await page.goto("/transactions")
    await expect(page.getByText("Nenhuma transação encontrada")).toBeVisible()
  })

  test("imports a credit card statement in PDF", async ({ page }) => {
    await signInToScenario(page, "imports/accounts")

    await importFile(page, "Cartão Nubank", "nubank_card.pdf")
    await expect(page).toHaveURL(/\/imports$/)
    await expect(page.locator("tbody tr").first()).toContainText(/Cartão Nubank.*Concluído\s+[1-9]\d*\s+0/s)

    await page.goto("/transactions")
    await expect(page.locator("tbody tr").first()).toContainText("Cartão Nubank")
  })

  test("updates the import row on the list when processing finishes", async ({ page }) => {
    const { import_id } = await signInToScenario<{ email_address: string, import_id: number }>(page, "notifications/pending_import")
    await page.goto("/imports")
    const row = page.locator(`#row_import_${import_id}`)
    await expect(row).toContainText("Pendente")
    await expect(page.locator("turbo-cable-stream-source[connected]")).toHaveCount(2)

    await appScenario("notifications/process_import", { import_id })

    await expect(row).toContainText(/Concluído\s+3\s+1/)
  })

  test("refuses a file that is not CSV or PDF", async ({ page }) => {
    await signInToScenario(page, "imports/accounts")

    await importFile(page, "Conta Nubank", "xp_card.txt")
    await expect(page.locator("#file_error")).toHaveText("Envie um arquivo .csv ou .pdf")
  })
})
