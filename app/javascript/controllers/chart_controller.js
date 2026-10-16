import { Controller } from "@hotwired/stimulus"
import "chart.js"

// Draws a report chart from data the server already summed; it only formats.
//
//   <div data-controller="chart" data-chart-kind-value="composition" data-chart-data-value='{"labels":[...],...}'>
//     <canvas data-chart-target="canvas"></canvas>
//     <p data-chart-target="fallback">Ative o JavaScript...</p>
//   </div>
//
// "composition" is a pie with one slice per label; "evolution" is one line per category across the months.
// Values arrive in cents; each slice or point may carry a breakdown shown in the tooltip.
// Categorical colors follow the dataviz reference palette, in its fixed order, so the same rank
// gets the same color in both charts; "Demais categorias" is always the neutral gray.
const PALETTE = ["#2a78d6", "#eb6834", "#1baf7a", "#eda100", "#e87ba4", "#008300", "#4a3aa7", "#e34948"]
const OTHERS = "#9ca3af"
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
    this.chart = new window.Chart(this.canvasTarget, this.kindValue === "evolution" ? this.evolution() : this.composition())
    this.fallbackTarget.hidden = true
  }

  disconnect() {
    this.chart?.destroy()
    this.fallbackTarget.hidden = false
  }

  // A slice cannot be negative, so a category with more refunds than spending is drawn as
  // nothing and left out of the legend; its tooltip still shows the real total.
  composition() {
    const { labels, values, breakdowns, others } = this.dataValue
    const colors = labels.map((_, index) => (others && index === labels.length - 1 ? OTHERS : PALETTE[index]))

    return {
      type: "pie",
      data: {
        labels,
        datasets: [{ data: values.map((cents) => Math.max(cents, 0) / 100), backgroundColor: colors, borderColor: SURFACE, borderWidth: 2 }]
      },
      options: this.options({
        plugins: {
          legend: { position: "bottom", labels: { color: TEXT, boxWidth: 12, filter: (item) => values[item.index] > 0 } },
          tooltip: {
            callbacks: {
              label: (context) => `${context.label}: ${money(values[context.dataIndex])}`,
              afterLabel: (context) => breakdownLines(breakdowns[context.dataIndex])
            }
          }
        }
      })
    }
  }

  evolution() {
    const { labels, datasets } = this.dataValue

    return {
      type: "line",
      data: {
        labels,
        datasets: datasets.map((dataset, index) => {
          const color = dataset.others ? OTHERS : PALETTE[index]

          return {
            label: dataset.label,
            data: dataset.values.map((cents) => cents / 100),
            borderColor: color,
            backgroundColor: color,
            borderWidth: 2,
            borderCapStyle: "round",
            borderJoinStyle: "round",
            pointRadius: 4,
            pointHoverRadius: 6,
            pointBorderColor: SURFACE,
            pointBorderWidth: 2
          }
        })
      },
      options: this.options({
        interaction: { mode: "index", intersect: false },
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
          x: { grid: { display: false }, ticks: { color: TEXT } },
          y: { grid: { color: GRID }, ticks: { color: TEXT, callback: (value) => currency.format(value) } }
        }
      })
    }
  }

  options(overrides) {
    return { responsive: true, maintainAspectRatio: false, animation: false, ...overrides }
  }
}
