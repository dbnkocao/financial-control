import path from "node:path"
import type { Page } from "@playwright/test"

// Presentation mode (DEMO=1): visible cursor and step captions in the recorded video.
// Outside demo mode every helper here is a no-op, so specs behave as usual.
export const DEMO = process.env.DEMO === "1"

// Tutorial images are written here first; `npm run demo` copies them to docs/tutorial/
// only when the recording passes, so a failed run never leaves a half-updated tutorial.
export const TUTORIAL_DIR = path.join(__dirname, "..", "..", "demo-videos", "tutorial")

// The cursor is attached to <html> so it survives Turbo navigations, which only swap <body>.
// The caption bar lives there too, so a Turbo visit removes it: each caption belongs to one screen.
export async function installOverlay(page: Page) {
  await page.addInitScript(() => {
    const install = () => {
      if (document.getElementById("demo-cursor")) return
      const cursor = document.createElement("div")
      cursor.id = "demo-cursor"
      Object.assign(cursor.style, {
        position: "fixed", top: "0", left: "0", width: "20px", height: "20px", margin: "-10px 0 0 -10px",
        borderRadius: "50%", background: "rgba(239, 68, 68, 0.5)", border: "2px solid rgb(239, 68, 68)",
        pointerEvents: "none", zIndex: "2147483647", transition: "transform 0.1s"
      })
      document.documentElement.appendChild(cursor)
      document.addEventListener("mousemove", (event) => {
        cursor.style.left = `${event.clientX}px`
        cursor.style.top = `${event.clientY}px`
      }, true)
      document.addEventListener("mousedown", () => { cursor.style.transform = "scale(0.6)" }, true)
      document.addEventListener("mouseup", () => { cursor.style.transform = "scale(1)" }, true)
      document.addEventListener("turbo:visit", () => document.getElementById("demo-caption")?.remove())
    }
    if (document.documentElement) install()
    else document.addEventListener("DOMContentLoaded", install)
  })
}

// Shows a caption bar at the bottom of the page and holds it long enough to read.
// Any navigation clears it, so call it after navigating.
export async function caption(page: Page, text: string) {
  if (!DEMO) return
  await page.evaluate((text) => {
    let bar = document.getElementById("demo-caption")
    if (!bar) {
      bar = document.createElement("div")
      bar.id = "demo-caption"
      Object.assign(bar.style, {
        position: "fixed", left: "50%", bottom: "32px", transform: "translateX(-50%)",
        padding: "12px 24px", borderRadius: "8px", background: "rgba(17, 24, 39, 0.85)", color: "white",
        font: "600 22px system-ui, sans-serif", pointerEvents: "none", zIndex: "2147483646"
      })
      document.documentElement.appendChild(bar)
    }
    bar.textContent = text
  }, text)
  await page.waitForTimeout(3500)
}

// Holds the last frame so the video does not end abruptly.
export async function pause(page: Page, ms = 2500) {
  if (DEMO) await page.waitForTimeout(ms)
}

// Saves a tutorial image as <name>.png in TUTORIAL_DIR, without the caption bar and the cursor.
export async function screenshot(page: Page, name: string) {
  if (!DEMO) return
  await page.screenshot({
    path: path.join(TUTORIAL_DIR, `${name}.png`),
    style: "#demo-caption, #demo-cursor { display: none !important; }"
  })
}
