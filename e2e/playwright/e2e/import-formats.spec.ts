import { test, expect, createUser, signIn, signInToScenario, answerNextConfirm, fixtureFile } from "../support/fixtures"

test.describe("Import formats", () => {
  test("creates a CSV format, renames it and previews a file with it", async ({ page }) => {
    await signIn(page, await createUser())

    await page.goto("/import_formats")
    await expect(page.getByText("Nenhum formato cadastrado")).toBeVisible()
    await page.getByRole("link", { name: "Novo formato" }).click()
    await page.getByLabel("Nome", { exact: true }).fill("Banco Exemplo")
    await page.getByLabel("Tipo de arquivo").selectOption({ label: "CSV" })
    await page.getByLabel("Cabeçalho do CSV").fill("Data,Valor,Identificador,Descrição")
    await page.getByLabel("Coluna da data").fill("Data")
    await page.getByLabel("Coluna do valor").fill("Valor")
    await page.getByLabel("Coluna da descrição").fill("Descrição")
    await page.getByLabel("Coluna do identificador").fill("Identificador")
    await page.getByLabel("Formato da data").fill("%d/%m/%Y")
    await page.getByLabel("Formato do valor").selectOption({ label: "Ponto decimal (1234.56)" })
    await page.getByLabel("Sinal", { exact: true }).selectOption({ label: "Manter o sinal" })
    await page.getByRole("button", { name: "Salvar" }).click()

    await expect(page.getByRole("status")).toHaveText("Formato criado")
    await expect(page.getByRole("row", { name: /Banco Exemplo\s+CSV/ })).toBeVisible()

    await page.getByRole("row", { name: /Banco Exemplo/ }).getByRole("link", { name: "Editar" }).click()
    await page.getByLabel("Nome", { exact: true }).fill("Banco Modelo")
    await page.getByRole("button", { name: "Salvar" }).click()
    await expect(page.getByRole("status")).toHaveText("Formato atualizado")

    await page.getByRole("row", { name: /Banco Modelo/ }).getByRole("link", { name: "Editar" }).click()
    await page.getByLabel("Arquivo", { exact: true }).setInputFiles(fixtureFile("nubank_checking.csv"))
    await page.getByRole("button", { name: "Testar" }).click()

    await expect(page.getByRole("heading", { name: "Prévia de Banco Modelo" })).toBeVisible()
    await expect(page.locator("tbody tr")).toHaveCount(4)
    await expect(page.locator("tbody tr").first()).toContainText("03/08/2026")

    await page.getByRole("link", { name: "Voltar" }).click()
    await expect(page.getByRole("heading", { name: "Editar formato" })).toBeVisible()
  })

  test("shows the error when the previewed file does not match the format", async ({ page }) => {
    await signInToScenario(page, "import_formats/in_use")

    await page.goto("/import_formats")
    await page.getByRole("row", { name: /Formato livre/ }).getByRole("link", { name: "Editar" }).click()
    await page.getByLabel("Arquivo", { exact: true }).setInputFiles(fixtureFile("xp_card.pdf"))
    await page.getByRole("button", { name: "Testar" }).click()

    await expect(page.getByRole("heading", { name: "Prévia de Formato livre" })).toBeVisible()
    await expect(page.getByRole("alert")).toBeVisible()
    await expect(page.locator("table")).toHaveCount(0)
  })

  test("deletes a free format and refuses one used by an account", async ({ page }) => {
    await signInToScenario(page, "import_formats/in_use")
    await page.goto("/import_formats")

    const confirmed = answerNextConfirm(page, true)
    await page.getByRole("row", { name: /Formato livre/ }).getByRole("button", { name: "Apagar" }).click()
    expect(await confirmed).toBe("Apagar o formato Formato livre?")
    await expect(page.getByRole("status")).toHaveText("Formato apagado")
    await expect(page.getByRole("row", { name: /Formato livre/ })).toHaveCount(0)

    answerNextConfirm(page, true)
    await page.getByRole("row", { name: /Formato em uso/ }).getByRole("button", { name: "Apagar" }).click()
    await expect(page.getByRole("alert")).toHaveText("Formato usado por 1 contas")
    await expect(page.getByRole("row", { name: /Formato em uso/ })).toBeVisible()
  })
})
