import { test, expect, appScenario, signInToScenario } from "../support/fixtures"

type PendingImport = { email_address: string, import_id: number }

test.describe("Notifications", () => {
  test("rings the bell when an import finishes and opens it on click", async ({ page }) => {
    const { import_id } = await signInToScenario<PendingImport>(page, "notifications/pending_import")
    await page.goto("/accounts")
    const bell = page.getByRole("button", { name: "Notificações" })
    const badge = page.locator("#notification_bell [data-notification-count]")
    await expect(badge).toHaveCount(0)
    await expect(page.locator("turbo-cable-stream-source[connected]")).toHaveCount(1)

    await appScenario("notifications/process_import", { import_id })

    await expect(badge).toHaveText("1")
    await expect(page).toHaveURL(/\/accounts$/)

    await bell.click()
    await page.getByRole("button", { name: /Importação de Conta Nubank concluída/ }).click()

    await expect(page).toHaveURL(new RegExp(`/imports/${import_id}$`))
    await expect(page.locator("[data-import-status]")).toHaveText("Concluído")
    await expect(badge).toHaveCount(0)
  })
})
