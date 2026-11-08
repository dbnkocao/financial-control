import { test, expect, createUser, signIn, appFactories, answerNextConfirm, type User } from "../support/fixtures"

type Category = { id: number }

async function createCategoryWithSubcategory(user: User) {
  const [ parent ] = await appFactories<Category>([ [ "create", "category", { user_id: user.id, name: "Alimentação", kind: "expense" } ] ])
  await appFactories([ [ "create", "category", { user_id: user.id, name: "Mercado", kind: "expense", parent_id: parent.id } ] ])
}

test.describe("Categories", () => {
  test("creates a top level category with its kind", async ({ page }) => {
    await signIn(page, await createUser())

    await page.goto("/categories")
    await expect(page.getByText("Nenhuma categoria cadastrada")).toBeVisible()
    await page.getByRole("link", { name: "Nova categoria" }).click()
    await page.getByLabel("Nome").fill("Salário")
    await page.getByLabel("Tipo", { exact: true }).selectOption({ label: "Receita" })
    await page.getByRole("button", { name: "Salvar" }).click()

    await expect(page.getByRole("status")).toHaveText("Categoria criada")
    await expect(page.getByRole("row", { name: /Salário\s+Receita/ })).toBeVisible()
  })

  test("changes the kind of a parent and its subcategories follow", async ({ page }) => {
    const user = await createUser()
    await createCategoryWithSubcategory(user)
    await signIn(page, user)

    await page.goto("/categories")
    await expect(page.getByRole("row", { name: /— Mercado\s+Despesa/ })).toBeVisible()
    await page.getByRole("row", { name: /^Alimentação/ }).getByRole("link", { name: "Editar" }).click()
    await page.getByLabel("Tipo", { exact: true }).selectOption({ label: "Transferência" })
    await page.getByRole("button", { name: "Salvar" }).click()

    await expect(page.getByRole("status")).toHaveText("Categoria atualizada")
    await expect(page.getByRole("row", { name: /^Alimentação\s+Transferência/ })).toBeVisible()
    await expect(page.getByRole("row", { name: /— Mercado\s+Transferência/ })).toBeVisible()
  })

  test("refuses a name reserved by the report", async ({ page }) => {
    await signIn(page, await createUser())

    await page.goto("/categories/new")
    await page.getByLabel("Nome").fill("Sem categoria")
    await page.getByLabel("Tipo", { exact: true }).selectOption({ label: "Despesa" })
    await page.getByRole("button", { name: "Salvar" }).click()

    await expect(page.getByRole("heading", { name: "Nova categoria" })).toBeVisible()
    await expect(page.locator("#name_error")).toContainText("é reservado pelo sistema")
  })

  test("deletes a parent together with its subcategories", async ({ page }) => {
    const user = await createUser()
    await createCategoryWithSubcategory(user)
    await signIn(page, user)

    await page.goto("/categories")
    const confirmed = answerNextConfirm(page, true)
    await page.getByRole("row", { name: /^Alimentação/ }).getByRole("button", { name: "Apagar" }).click()

    expect(await confirmed).toBe("Apagar a categoria Alimentação? As subcategorias dela também são apagadas, e as transações de todas voltam para Sem categoria.")
    await expect(page.getByRole("status")).toHaveText("Categoria apagada")
    await expect(page.getByText("Nenhuma categoria cadastrada")).toBeVisible()
  })
})
