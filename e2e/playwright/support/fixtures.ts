import path from "node:path"
import { test as base, expect, type Page } from "@playwright/test"
import { app, appFactories } from "./on-rails"

export { expect }
export { app, appFactories, appScenario } from "./on-rails"

export const PASSWORD = "senha-segura"

export type User = { id: number, email_address: string }
export type Email = { to: string[], subject: string, text: string }

// Every test starts with an empty database.
export const test = base.extend<{ cleanDatabase: void }>({
  cleanDatabase: [ async ({}, use) => {
    await app("clean")
    await use()
  }, { auto: true } ]
})

export async function createUser(attributes: Record<string, unknown> = {}): Promise<User> {
  const [ user ] = await appFactories<User>([ [ "create", "user", attributes ] ])
  return user
}

export async function signIn(page: Page, user: { email_address: string }, password = PASSWORD) {
  await page.goto("/session/new")
  await page.getByLabel("E-mail").fill(user.email_address)
  await page.getByLabel("Senha").fill(password)
  await page.getByRole("button", { name: "Entrar" }).click()
  await expect(page.locator("[data-component=sidebar]")).toBeAttached()
}

export function fixtureFile(name: string) {
  return path.join(__dirname, "..", "..", "..", "spec", "fixtures", "files", name)
}

// Accepts or dismisses the next turbo_confirm dialog.
export function answerNextConfirm(page: Page, accept: boolean) {
  page.once("dialog", (dialog) => accept ? dialog.accept() : dialog.dismiss())
}
