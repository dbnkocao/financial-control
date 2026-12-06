import path from "node:path"
import { test as base, expect, type Page } from "@playwright/test"
import { app, appFactories, appScenario } from "./on-rails"

export { expect }
export type { Page } from "@playwright/test"
export { app, appFactories, appScenario } from "./on-rails"
export { caption, pause, screenshot } from "./demo"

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
  await page.getByLabel("Senha", { exact: true }).fill(password)
  await page.getByRole("button", { name: "Entrar" }).click()
  await expect(page.locator("[data-component=sidebar]")).toBeAttached()
}

// Opens the activation link from the last e-mail and activates the account, which signs in.
export async function confirmEmail(page: Page, email_address: string) {
  const email = await app<Email>("last_email")
  expect(email.to).toEqual([ email_address ])
  const link = email.text.match(/https?:\/\/\S+\/email_confirmations\/\S+\/edit/)
  expect(link).not.toBeNull()

  await page.goto(new URL(link![0]).pathname)
  await page.getByRole("button", { name: "Ativar conta" }).click()
  await expect(page.getByRole("status")).toHaveText("Conta ativada")
}

export function fixtureFile(name: string) {
  return path.join(__dirname, "..", "..", "..", "spec", "fixtures", "files", name)
}

// Accepts or dismisses the next turbo_confirm dialog and resolves with its message.
export function answerNextConfirm(page: Page, accept: boolean): Promise<string> {
  return new Promise((resolve) => {
    page.once("dialog", async (dialog) => {
      resolve(dialog.message())
      await (accept ? dialog.accept() : dialog.dismiss())
    })
  })
}

export type Signed = { email_address: string }

// Runs a scenario from e2e/app_commands/scenarios and signs in as the user it returns.
export async function signInToScenario<T extends Signed>(page: Page, name: string, options: unknown = {}): Promise<T> {
  const data = await appScenario<T>(name, options)
  await signIn(page, data)
  return data
}
