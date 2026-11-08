import { test, expect, createUser, signIn } from "../support/fixtures"

test.describe("Sidebar navigation on a phone", () => {
  test.use({ viewport: { width: 390, height: 844 } })

  test("opens and closes the off-canvas sidebar", async ({ page }) => {
    await signIn(page, await createUser())

    await page.goto("/accounts")
    const backdrop = page.locator("[data-disclosure-target='backdrop']")
    await expect(backdrop).toBeHidden()

    await page.getByRole("button", { name: "Abrir menu" }).click()
    await expect(backdrop).toBeVisible()

    await backdrop.click()
    await expect(backdrop).toBeHidden()
  })
})
