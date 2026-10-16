require "rails_helper"

RSpec.describe "Report chart", type: :system do
  it "draws both charts in chart view and switches back to the table with the same period" do
    user = create(:user)
    account = create(:account, user: user)
    import = create(:import, account: account)
    groceries = create(:category, user: user, name: "Mercado")
    produce = create(:category, user: user, name: "Hortifruti", parent: groceries)
    transport = create(:category, user: user, name: "Transporte")
    refunds = create(:category, user: user, name: "Lazer")
    [ [ groceries, -1000, 7 ], [ produce, -700, 8 ], [ transport, -2000, 8 ], [ refunds, 3000, 8 ] ].each do |category, cents, number|
      create(:transaction, import: import, account: account, category: category, category_source: "rule",
        amount_cents: cents, reference_month: Date.new(2026, number, 1))
    end
    sign_in_as user

    visit reports_path(from: "2026-07", to: "2026-08")
    click_on "Gráfico"

    expect(page).to have_current_path(/view=chart/)
    expect(page).to have_css("h2", text: "Gasto por categoria no período")
    expect(page).to have_css("h2", text: "Evolução do gasto por categoria")
    expect(page).to have_no_text("Ative o JavaScript para ver o gráfico ou use o modo Tabela.")
    drawn = page.evaluate_script(<<~JS)
      Array.from(document.querySelectorAll("[data-controller=chart] canvas"))
        .map((canvas) => window.Chart.getChart(canvas) !== undefined && canvas.width > 0)
    JS
    expect(drawn).to eq([ true, true ])
    types = page.evaluate_script(<<~JS)
      Array.from(document.querySelectorAll("[data-controller=chart] canvas")).map((canvas) => window.Chart.getChart(canvas).config.type)
    JS
    expect(types).to eq([ "pie", "line" ])
    expect(page).to have_no_css("table")

    tooltip = ->(kind, dataset_index, index) do
      page.evaluate_script(<<~JS)
        (() => {
          const chart = window.Chart.getChart(document.querySelector("[data-chart-kind-value=#{kind}] canvas"))
          chart.tooltip.setActiveElements([ { datasetIndex: #{dataset_index}, index: #{index} } ], { x: 0, y: 0 })
          chart.update()
          return chart.tooltip.body.flatMap((item) => [ ...item.lines, ...item.after ]).map((line) => line.replace(/\\s/g, " "))
        })()
      JS
    end
    expect(tooltip.call("composition", 0, 1)).to eq([ "Mercado: R$ 17,00", "  Mercado: R$ 10,00", "  Hortifruti: R$ 7,00" ])
    expect(tooltip.call("composition", 0, 0)).to eq([ "Transporte: R$ 20,00" ])
    expect(tooltip.call("evolution", 1, 1)).to eq([ "Mercado: R$ 7,00", "  Hortifruti: R$ 7,00" ])
    expect(tooltip.call("composition", 0, 2)).to eq([ "Lazer: -R$ 30,00" ])
    expect(tooltip.call("evolution", 2, 1)).to eq([ "Lazer: -R$ 30,00" ])
    pie = <<~JS
      window.Chart.getChart(document.querySelector("[data-chart-kind-value=composition] canvas"))
    JS
    expect(page.evaluate_script("#{pie.strip}.data.datasets[0].data")).to eq([ 20, 17, 0 ])
    legend = page.evaluate_script("#{pie.strip}.legend.legendItems.map((item) => item.text)")
    expect(legend).to eq([ "Transporte", "Mercado" ])

    click_on "Tabela"

    expect(page).to have_css("thead th", text: "07/2026")
    expect(page).to have_css("thead th", text: "08/2026")
    expect(page.all("tbody tr").last.all("td").last.text).to eq("R$ 7,00")
  end
end
