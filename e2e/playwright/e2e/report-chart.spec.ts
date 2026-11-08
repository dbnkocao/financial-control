import { test, expect, signInToScenario, type Page } from "../support/fixtures"

declare global {
  interface Window { Chart: any }
}

function tooltip(page: Page, kind: string, datasetIndex: number, index: number) {
  return page.evaluate(({ kind, datasetIndex, index }) => {
    const chart = window.Chart.getChart(document.querySelector(`[data-chart-kind-value=${kind}] canvas`))
    chart.tooltip.setActiveElements([ { datasetIndex, index } ], { x: 0, y: 0 })
    chart.update()
    return chart.tooltip.body
      .flatMap((item: { lines: string[], after: string[] }) => [ ...item.lines, ...item.after ])
      .map((line: string) => line.replace(/\s/g, " "))
  }, { kind, datasetIndex, index })
}

test("draws both charts in chart view and switches back to the table with the same period", async ({ page }) => {
  await signInToScenario(page, "reports/chart")

  await page.goto("/reports?from=2026-07&to=2026-08")
  await page.getByRole("link", { name: "Gráfico" }).click()

  await expect(page).toHaveURL(/view=chart/)
  await expect(page.getByRole("heading", { name: "Gasto por categoria no período" })).toBeVisible()
  await expect(page.getByRole("heading", { name: "Evolução do gasto por categoria" })).toBeVisible()
  await expect(page.locator("main")).not.toContainText("Ative o JavaScript para ver o gráfico", { useInnerText: true })
  await expect.poll(() => page.evaluate(() =>
    Array.from(document.querySelectorAll("[data-controller=chart] canvas"))
      .map((canvas) => window.Chart?.getChart(canvas) !== undefined && (canvas as HTMLCanvasElement).width > 0)
  )).toEqual([ true, true ])
  const types = await page.evaluate(() =>
    Array.from(document.querySelectorAll("[data-controller=chart] canvas")).map((canvas) => window.Chart.getChart(canvas).config.type)
  )
  expect(types).toEqual([ "pie", "line" ])
  await expect(page.locator("table")).toHaveCount(0)

  expect(await tooltip(page, "composition", 0, 1)).toEqual([ "Mercado: R$ 17,00", "  Mercado: R$ 10,00", "  Hortifruti: R$ 7,00" ])
  expect(await tooltip(page, "composition", 0, 0)).toEqual([ "Transporte: R$ 20,00" ])
  expect(await tooltip(page, "evolution", 1, 1)).toEqual([ "Mercado: R$ 7,00", "  Hortifruti: R$ 7,00" ])
  expect(await tooltip(page, "composition", 0, 2)).toEqual([ "Lazer: -R$ 30,00" ])
  expect(await tooltip(page, "evolution", 2, 1)).toEqual([ "Lazer: -R$ 30,00" ])

  const pie = await page.evaluate(() => {
    const chart = window.Chart.getChart(document.querySelector("[data-chart-kind-value=composition] canvas"))
    return { data: chart.data.datasets[0].data, legend: chart.legend.legendItems.map((item: { text: string }) => item.text) }
  })
  expect(pie).toEqual({ data: [ 20, 17, 0 ], legend: [ "Transporte", "Mercado" ] })

  await page.getByRole("link", { name: "Tabela" }).click()

  await expect(page.locator("thead th", { hasText: "07/2026" })).toBeVisible()
  await expect(page.locator("thead th", { hasText: "08/2026" })).toBeVisible()
  await expect(page.locator("tbody tr").last().locator("td").last()).toHaveText(/^R\$\s7,00$/)
})
