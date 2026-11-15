import { defineConfig, devices } from "@playwright/test"

const port = 5017

export default defineConfig({
  testDir: "./playwright/e2e",
  // Every test resets the one e2e database, so tests run one at a time.
  workers: 1,
  fullyParallel: false,
  forbidOnly: !!process.env.CI,
  retries: process.env.CI ? 1 : 0,
  reporter: process.env.CI ? [ [ "list" ], [ "html", { open: "never" } ] ] : "list",
  use: {
    baseURL: `http://localhost:${port}`,
    locale: "pt-BR",
    timezoneId: "America/Sao_Paulo",
    trace: "retain-on-failure",
    screenshot: "only-on-failure"
  },
  projects: [ { name: "chromium", use: { ...devices["Desktop Chrome"] } } ],
  webServer: {
    command: `bin/rails tailwindcss:build && bin/rails server -p ${port}`,
    cwd: "..",
    url: `http://localhost:${port}/up`,
    env: { RAILS_ENV: "test", E2E: "1", IMPORT_FORMAT_AI_MODEL: "" },
    reuseExistingServer: !process.env.CI,
    timeout: 120_000
  }
})
