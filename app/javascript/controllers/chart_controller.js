import { Controller } from "@hotwired/stimulus"
import "chart.js"

// Draws a report chart from data the server already summed; it only formats.
//
//   <div data-controller="chart" data-chart-kind-value="composition" data-chart-data-value='{"labels":[...],...}'>
//     <canvas data-chart-target="canvas"></canvas>
//     <p data-chart-target="fallback">Ative o JavaScript...</p>
//   </div>
//
// "composition" is one horizontal bar per label; "evolution" is one stacked bar per month.
// Values arrive in cents; each bar or segment may carry a breakdown shown in the tooltip.
// Categorical colors follow the dataviz reference palette, in its fixed order.
const PALETTE = ["#2a78d6", "#eb6834", "#1baf7a", "#eda100", "#e87ba4", "#008300", "#4a3aa7", "#e34948"]
const SURFACE = "#ffffff"
const GRID = "#e5e7eb"
const TEXT = "#374151"
const currency = new Intl.NumberFormat("pt-BR", { style: "currency", currency: "BRL" })
const money = (cents) => currency.format(cents / 100)
const breakdownLines = (parts) => parts.map((part) => `  ${part.label}: ${money(part.cents)}`)

export default class extends Controller {
  static targets = ["canvas", "fallback"]
  static values = { kind: String, data: Object }

  connect() {
    this.fallbackTarget.hidden = true
    this.chart = new window.Chart(this.canvasTarget, this.kindValue === "evolution" ? this.evolution() : this.composition())
  }

  disconnect() {
    this.chart?.destroy()
    this.fallbackTarget.hidden = false
  }

  composition() {
    const { labels, values, breakdowns } = this.dataValue

    return {
      type: "bar",
      data: {
        labels,
        datasets: [{ data: values.map((cents) => cents / 100), backgroundColor: PALETTE[0], borderRadius: 4, maxBarThickness: 28 }]
      },
      options: this.options({
        indexAxis: "y",
        plugins: {
          legend: { display: false },
          tooltip: {
            callbacks: {
              label: (context) => `${context.label}: ${money(values[context.dataIndex])}`,
              afterLabel: (context) => breakdownLines(breakdowns[context.dataIndex])
            }
          }
        },
        scales: {
          x: { grid: { color: GRID }, ticks: { color: TEXT, callback: (value) => currency.format(value) } },
          y: { grid: { display: false }, ticks: { color: TEXT } }
        }
      })
    }
  }

  evolution() {
    const { labels, datasets } = this.dataValue

    return {
      type: "bar",
      data: {
        labels,
        datasets: datasets.map((dataset, index) => ({
          label: dataset.label,
          data: dataset.values.map((cents) => cents / 100),
          backgroundColor: PALETTE[index],
          borderColor: SURFACE,
          borderWidth: 2,
          borderRadius: 4,
          maxBarThickness: 48
        }))
      },
      options: this.options({
        plugins: {
          legend: { position: "bottom", labels: { color: TEXT, boxWidth: 12 } },
          tooltip: {
            callbacks: {
              label: (context) => `${context.dataset.label}: ${money(datasets[context.datasetIndex].values[context.dataIndex])}`,
              afterLabel: (context) => breakdownLines(datasets[context.datasetIndex].breakdowns[context.dataIndex])
            }
          }
        },
        scales: {
          x: { stacked: true, grid: { display: false }, ticks: { color: TEXT } },
          y: { stacked: true, grid: { color: GRID }, ticks: { color: TEXT, callback: (value) => currency.format(value) } }
        }
      })
    }
  }

  options(overrides) {
    return { responsive: true, maintainAspectRatio: false, animation: false, ...overrides }
  }
}
