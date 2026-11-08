import { request, expect, type APIRequestContext } from "@playwright/test"
import config from "../../playwright.config"

// Runs the Ruby files in e2e/app_commands on the e2e server (cypress-on-rails).
let context: Promise<APIRequestContext> | undefined

async function appCommands(data: object): Promise<unknown[]> {
  context ??= request.newContext({ baseURL: config.use?.baseURL })
  const response = await (await context).post("/__e2e__/command", { data })
  expect(response.ok(), await response.text()).toBeTruthy()
  return response.json()
}

export async function app<T = unknown>(name: string, options: unknown = {}): Promise<T> {
  const [ result ] = await appCommands({ name, options })
  return result as T
}

export function appScenario<T = unknown>(name: string, options: unknown = {}): Promise<T> {
  return app<T>(`scenarios/${name}`, options)
}

// Each entry is [ method, factory, ...traits, attributes ], e.g. [ "create", "user", { email_address: "a@b.c" } ].
export function appFactories<T = unknown>(entries: unknown[][]): Promise<T[]> {
  return app<T[]>("factory_bot", entries)
}
