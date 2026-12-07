import { test, expect, appScenario, signInToScenario } from "../support/fixtures"

type PendingImport = { email_address: string, import_id: number, second_import_id: number }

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

  test("keeps the dropdown open when another import finishes", async ({ page }) => {
    const { import_id, second_import_id } = await signInToScenario<PendingImport>(page, "notifications/pending_import")
    await page.goto("/accounts")
    const badge = page.locator("#notification_bell [data-notification-count]")
    const items = page.locator("#notification_bell [data-component=notifications] li")
    await expect(page.locator("turbo-cable-stream-source[connected]")).toHaveCount(1)

    await appScenario("notifications/process_import", { import_id })
    await expect(badge).toHaveText("1")
    await page.getByRole("button", { name: "Notificações" }).click()
    await expect(items).toHaveCount(1)

    await appScenario("notifications/process_import", { import_id: second_import_id })

    await expect(badge).toHaveText("2")
    await expect(items).toHaveCount(2)
    await expect(items.first()).toBeVisible()
  })

  test("marks the listed notifications as read keeping the dropdown open", async ({ page }) => {
    const { import_id, second_import_id } = await signInToScenario<PendingImport>(page, "notifications/pending_import")
    await page.goto("/accounts")
    const badge = page.locator("#notification_bell [data-notification-count]")
    const items = page.locator("#notification_bell [data-component=notifications] li")
    const markAll = page.getByRole("button", { name: "Marcar todas como lidas" })
    await expect(page.locator("turbo-cable-stream-source[connected]")).toHaveCount(1)

    await appScenario("notifications/process_import", { import_id })
    await appScenario("notifications/process_import", { import_id: second_import_id })
    await expect(badge).toHaveText("2")
    await page.getByRole("button", { name: "Notificações" }).click()

    await markAll.click()

    await expect(badge).toHaveCount(0)
    await expect(markAll).toHaveCount(0)
    await expect(items).toHaveCount(2)
    await expect(items.first()).toBeVisible()
    await expect(page).toHaveURL(/\/accounts$/)
  })

  test.describe("on a phone", () => {
    test.use({ viewport: { width: 390, height: 844 } })

    test("opens the bell from the keyboard without opening the sidebar", async ({ page }) => {
      await signInToScenario<PendingImport>(page, "notifications/pending_import")
      await page.goto("/accounts")

      await page.getByRole("button", { name: "Notificações" }).focus()
      await page.keyboard.press("Enter")

      await expect(page.getByText("Nenhuma notificação")).toBeVisible()
      await expect(page.getByRole("complementary", { name: "Navegação principal" })).toHaveClass(/-translate-x-full/)
      await expect(page.locator("[data-component=sidebar] > div").first()).toBeHidden()
    })
  })
})
