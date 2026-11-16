import { existsSync, readFileSync } from "node:fs"
import path from "node:path"
import { parseEnv } from "node:util"
import { defineConfig, devices } from "@playwright/test"
// DEMO=1 records a slowed-down video of each test for presentations.
import { DEMO as demo } from "./playwright/support/demo"

const port = 5017

// The real AI model is only called while recording: DEMO=1 copies the model, provider and
// API keys from the app's .env (non-empty values already in the environment win). Nothing else is
// copied, so the test server never picks up unrelated settings such as a DATABASE_URL.
// The regular suite always runs without a model.
const appEnvFile = path.join(__dirname, "..", ".env")
const AI_SETTING = /^(IMPORT_FORMAT_AI_MODEL|IMPORT_FORMAT_AI_PROVIDER|OLLAMA_API_BASE|[A-Z]+_API_KEY)$/
if (demo && existsSync(appEnvFile)) {
  for (const [ name, value ] of Object.entries(parseEnv(readFileSync(appEnvFile, "utf8")))) {
    if (AI_SETTING.test(name) && !process.env[name]) process.env[name] = value
  }
}
// Without a model the AI import option never shows up, so stop now instead of timing out mid-recording.
// A missing or wrong API key fails the import itself, and demo.spec stops with its message.
if (demo && !process.env.IMPORT_FORMAT_AI_MODEL) {
  throw new Error(`DEMO=1 needs IMPORT_FORMAT_AI_MODEL and the provider API key, in the environment or in ${appEnvFile}`)
}

export default defineConfig({
  testDir: "./playwright/e2e",
  // Demo mode runs the server with the real AI model, which other specs expect to be off.
  ...(demo && { testMatch: "demo.spec.ts" }),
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
    // The server inherits process.env, so in demo mode it gets the model and key loaded above.
    env: { RAILS_ENV: "test", E2E: "1", ...(!demo && { IMPORT_FORMAT_AI_MODEL: "" }) },
    // A server left running by the regular suite has no AI model, so the recording never reuses one.
    reuseExistingServer: !process.env.CI && !demo,
    timeout: 120_000
  }
})
