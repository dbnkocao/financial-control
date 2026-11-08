import { test, expect, createUser, signIn, appFactories } from "../support/fixtures"

test.describe("Import format field visibility", () => {
  test("shows only the fields for the selected file type", async ({ page }) => {
    await signIn(page, await createUser())

    await page.goto("/import_formats/new")
    await expect(page.getByLabel("Cabeçalho do CSV")).toBeHidden()
    await expect(page.getByLabel("Padrão da linha")).toBeHidden()

    await page.getByLabel("Tipo de arquivo").selectOption({ label: "CSV" })
    await expect(page.getByLabel("Cabeçalho do CSV")).toBeVisible()
    await expect(page.getByLabel("Padrão da linha")).toBeHidden()

    await page.getByLabel("Tipo de arquivo").selectOption({ label: "PDF" })
    await expect(page.getByLabel("Cabeçalho do CSV")).toBeHidden()
    await expect(page.getByLabel("Padrão da linha")).toBeVisible()
  })

  test("shows the fields matching the saved file type when editing", async ({ page }) => {
    const user = await createUser()
    const [ format ] = await appFactories<{ id: number }>([ [ "create", "import_format", "cartao_xp", { user_id: user.id } ] ])
    await signIn(page, user)

    await page.goto(`/import_formats/${format.id}/edit`)

    await expect(page.getByLabel("Padrão da linha")).toBeVisible()
    await expect(page.getByLabel("Cabeçalho do CSV")).toBeHidden()
  })
})
