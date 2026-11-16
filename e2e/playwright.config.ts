import { existsSync } from "node:fs"
import path from "node:path"
import { defineConfig, devices } from "@playwright/test"

const port = 5017
// DEMO=1 records a slowed-down video of each test for presentations.
const demo = !!process.env.DEMO

// The real AI model is only called while recording: DEMO=1 loads the model and API key
// from the app's .env. The regular suite always runs without a model.
const appEnvFile = path.join(__dirname, "..", ".env")
if (demo && existsSync(appEnvFile)) process.loadEnvFile(appEnvFile)
const envValue = (name: string) => (process.env[name] ?? "").split("#")[0].trim()
const ai: Record<string, string> = demo ? { IMPORT_FORMAT_AI_MODEL: envValue("IMPORT_FORMAT_AI_MODEL"), IMPORT_FORMAT_AI_PROVIDER: envValue("IMPORT_FORMAT_AI_PROVIDER") } : { IMPORT_FORMAT_AI_MODEL: "" }
// Without a model the AI import option never shows up, so stop now instead of timing out mid-recording.
if (demo && !ai.IMPORT_FORMAT_AI_MODEL) {
  throw new Error(`DEMO=1 needs IMPORT_FORMAT_AI_MODEL and the provider API key, in the environment or in ${appEnvFile}`)
}

export default defineConfig({
  testDir: "./playwright/e2e",
  outputDir: demo ? "demo-videos" : "test-results",
  ...(demo && { timeout: 10 * 60_000 }),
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
  projects: [ {
    name: "chromium",
    use: {
      ...devices["Desktop Chrome"],
      ...(demo && {
        viewport: { width: 1280, height: 720 },
        video: { mode: "on", size: { width: 1280, height: 720 } },
        launchOptions: { slowMo: 800 }
      })
    }
  } ],
  webServer: {
    command: `bin/rails tailwindcss:build && bin/rails server -p ${port}`,
    cwd: "..",
    url: `http://localhost:${port}/up`,
    env: { RAILS_ENV: "test", E2E: "1", ...ai },
    // A server left running by the regular suite has no AI model, so the recording never reuses one.
    reuseExistingServer: !process.env.CI && !demo,
    timeout: 120_000
  }
})
