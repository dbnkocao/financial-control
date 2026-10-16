require "rails_helper"

RSpec.describe "Reports", type: :request do
  let(:user) { create(:user) }
  let(:account) { create(:account, user: user) }
  let(:import) { create(:import, account: account) }
  let(:month) { Date.new(2026, 8, 1) }
  let(:groceries) { create(:category, user: user, name: "Mercado") }
  let(:transport) { create(:category, user: user, name: "Transporte") }

  before { sign_in_as user }

  def transaction(amount_cents, category: nil, reference_month: month)
    create(:transaction, import: import, account: account, amount_cents: amount_cents, reference_month: reference_month,
      category: category, category_source: ("rule" if category))
  end

  def rows
    css_select("tbody tr").map { |row| row.css("th, td").map { |cell| cell.text.strip } }
  end

  describe "GET /reports/aaaa-mm" do
    it "shows one row per expense category with its spending and the month total, without transfer and income" do
      transaction(-123456, category: groceries)
      transaction(-4000, category: transport)
      transaction(-300000, category: create(:category, user: user, name: "Transferência", kind: "transfer"))
      transaction(500000, category: create(:category, user: user, name: "Receita", kind: "income"))

      get report_path("2026-08")

      expect(response).to have_http_status(:ok)
      expect(rows).to eq([
        [ "Mercado", "R$ 1.234,56" ],
        [ "Transporte", "R$ 40,00" ],
        [ "Total", "R$ 1.274,56" ]
      ])
    end

    it "nets a refund and shows a refund-only category as negative" do
      transaction(-10000, category: groceries)
      transaction(3000, category: groceries)
      transaction(3000, category: transport)

      get report_path("2026-08")

      expect(rows).to eq([
        [ "Mercado", "R$ 70,00" ],
        [ "Transporte", "-R$ 30,00" ],
        [ "Total", "R$ 40,00" ]
      ])
    end

    it "shows the uncategorized row last and counts it in the total" do
      transaction(-50000)
      transaction(-4000, category: groceries)

      get report_path("2026-08")

      expect(rows).to eq([
        [ "Mercado", "R$ 40,00" ],
        [ "Sem categoria", "R$ 500,00" ],
        [ "Total", "R$ 540,00" ]
      ])
    end

    it "hides categories whose net spending in the month is zero" do
      transaction(-4000, category: groceries)
      transaction(4000, category: groceries)
      transaction(-1000, category: transport)

      get report_path("2026-08")

      expect(rows).to eq([ [ "Transporte", "R$ 10,00" ], [ "Total", "R$ 10,00" ] ])
    end

    it "warns about one uncategorized transaction in the singular, linking to the month's queue" do
      transaction(-50000)

      get report_path("2026-08")

      assert_select "a[href=?]", transactions_path(uncategorized: 1, month: "2026-08"), text: "1 transação sem categoria"
    end

    it "warns about several uncategorized transactions in the plural, linking to the month's queue" do
      3.times { transaction(-1000) }

      get report_path("2026-08")

      assert_select "a[href=?]", transactions_path(uncategorized: 1, month: "2026-08"), text: "3 transações sem categoria"
    end

    it "shows no warning and no uncategorized row when everything has a category" do
      transaction(-4000, category: groceries)

      get report_path("2026-08")

      expect(response.body).not_to include("sem categoria")
      expect(rows.map(&:first)).not_to include("Sem categoria")
    end

    it "links each category to its transactions in the month and the uncategorized row to the month's queue" do
      transaction(-4000, category: groceries)
      transaction(-1000)

      get report_path("2026-08")

      assert_select "tbody tr:nth-child(1) a[href=?]", transactions_path(month: "2026-08", category_id: groceries.id), text: "Mercado"
      assert_select "tbody tr:nth-child(2) a[href=?]", transactions_path(uncategorized: 1, month: "2026-08"), text: "Sem categoria"
    end

    it "indents a subcategory row with a — prefixed name and links its value to its own transactions" do
      fruits = create(:category, user: user, name: "Frutas", parent: groceries)
      transaction(-4000, category: groceries)
      transaction(-1500, category: fruits)

      get report_path("2026-08")

      expect(rows).to eq([
        [ "Mercado", "R$ 40,00" ],
        [ "— Frutas", "R$ 15,00" ],
        [ "Total", "R$ 55,00" ]
      ])
      assert_select "tbody tr:nth-child(2) td.pl-8 a[href=?]", transactions_path(month: "2026-08", category_id: fruits.id), text: "— Frutas"
    end

    it "shows a stub parent row without a link and without a value when it has no direct spending" do
      fruits = create(:category, user: user, name: "Frutas", parent: groceries)
      transaction(-1500, category: fruits)

      get report_path("2026-08")

      expect(rows).to eq([
        [ "Mercado", "" ],
        [ "— Frutas", "R$ 15,00" ],
        [ "Total", "R$ 15,00" ]
      ])
      assert_select "tbody tr:nth-child(1) td a", count: 0
    end

    it "shows the empty state with a link to import when the month has no transaction" do
      transaction(-4000, category: groceries, reference_month: Date.new(2026, 9, 1))

      get report_path("2026-08")

      assert_select "[data-component=empty-state]" do
        assert_select "*", text: /Nenhuma transação neste mês/
        assert_select "a[href=?]", new_import_path
      end
      assert_select "table", count: 0
    end

    it "responds 404 to a month segment outside aaaa-mm or with a month outside 01-12" do
      %w[2026-13 2026-00 2026-9 abc].each do |segment|
        get "/reports/#{segment}"

        expect(response).to have_http_status(:not_found), "expected 404 for #{segment}"
      end
    end

    it "sums only the session user's transactions" do
      create(:transaction, amount_cents: -700, reference_month: month)
      transaction(-4000, category: groceries)
      create(:transaction, amount_cents: -900, reference_month: month)

      get report_path("2026-08")

      expect(rows).to eq([ [ "Mercado", "R$ 40,00" ], [ "Total", "R$ 40,00" ] ])
    end

    it "redirects a visitor without a session to the login page" do
      delete session_path

      get report_path("2026-08")

      expect(response).to have_http_status(:found)
      expect(response).to redirect_to(new_session_path)
    end
  end

  describe "GET /reports" do
    def months_in_header = css_select("thead th").drop(1).map { |cell| cell.text.strip }
    def period = { from: "2026-07", to: "2026-09" }

    before do
      transaction(-10000, category: transport, reference_month: Date.new(2026, 7, 1))
      transaction(3000, category: transport, reference_month: Date.new(2026, 7, 1))
      transaction(-4000, category: groceries, reference_month: Date.new(2026, 8, 1))
      transaction(-2500, reference_month: Date.new(2026, 8, 1))
      transaction(3000, category: groceries, reference_month: Date.new(2026, 9, 1))
      transaction(-300000, category: create(:category, user: user, name: "Transferência", kind: "transfer"), reference_month: Date.new(2026, 9, 1))
    end

    it "shows the period months in chronological order, each linking to its monthly report, then a Total column" do
      get reports_path(period)

      expect(response).to have_http_status(:ok)
      expect(months_in_header).to eq([ "07/2026", "08/2026", "09/2026", "Total" ])
      %w[2026-07 2026-08 2026-09].each do |segment|
        assert_select "thead th a[href=?]", report_path(segment)
      end
    end

    it "pins the category and total cells of every row while the months scroll" do
      get reports_path(period)

      css_select("tbody tr").each do |row|
        first, *months, last = row.css("th, td").map { |cell| cell["class"].split }
        expect(first).to include("sticky", "left-0")
        months.each { |classes| expect(classes).not_to include("sticky") }
        expect(last).to include("sticky", "right-0")
      end
    end

    it "defaults to the 12 consecutive months ending in the most recent month with data" do
      travel_to Date.new(2026, 10, 4) do
        get reports_path
      end

      expect(months_in_header).to eq(
        %w[10/2025 11/2025 12/2025 01/2026 02/2026 03/2026 04/2026 05/2026 06/2026 07/2026 08/2026 09/2026] + [ "Total" ]
      )
    end

    it "lists categories by name, then uncategorized, with each cell, the row total and the period total" do
      get reports_path(period)

      expect(rows).to eq([
        [ "Mercado", "", "R$ 40,00", "-R$ 30,00", "R$ 10,00" ],
        [ "Transporte", "R$ 70,00", "", "", "R$ 70,00" ],
        [ "Sem categoria", "", "R$ 25,00", "", "R$ 25,00" ],
        [ "Total", "R$ 70,00", "R$ 65,00", "-R$ 30,00", "R$ 105,00" ]
      ])
    end

    it "shows a negative row total with its sign" do
      get reports_path(from: "2026-09", to: "2026-09")

      expect(rows).to eq([
        [ "Mercado", "-R$ 30,00", "-R$ 30,00" ],
        [ "Total", "-R$ 30,00", "-R$ 30,00" ]
      ])
    end

    it "shows a month without spending as an empty column with a zero total" do
      get reports_path(from: "2026-06", to: "2026-07")

      expect(months_in_header).to eq([ "06/2026", "07/2026", "Total" ])
      expect(rows).to eq([
        [ "Transporte", "", "R$ 70,00", "R$ 70,00" ],
        [ "Total", "R$ 0,00", "R$ 70,00", "R$ 70,00" ]
      ])
    end

    it "sums only the chosen categories" do
      get reports_path(period.merge(category_ids: [ groceries.id.to_s ]))

      expect(rows).to eq([
        [ "Mercado", "", "R$ 40,00", "-R$ 30,00", "R$ 10,00" ],
        [ "Total", "R$ 0,00", "R$ 40,00", "-R$ 30,00", "R$ 10,00" ]
      ])
    end

    it "leaves out another user's spending in the same month" do
      other = create(:category, name: "Mercado")
      create(:transaction, category: other, category_source: "rule", amount_cents: -999, reference_month: Date.new(2026, 8, 1))

      get reports_path(period)

      expect(rows.last).to eq([ "Total", "R$ 70,00", "R$ 65,00", "-R$ 30,00", "R$ 105,00" ])
    end

    it "matches each month's total with the monthly report" do
      get reports_path(period)
      history_totals = rows.last.drop(1).first(3)

      monthly_totals = %w[2026-07 2026-08 2026-09].map do |segment|
        get report_path(segment)
        rows.last.last
      end

      expect(history_totals).to eq(monthly_totals)
    end

    it "links category cells to the month's category transactions and uncategorized cells to the month's queue" do
      get reports_path(period)

      assert_select "tbody tr:nth-child(1) td a[href=?]", transactions_path(month: "2026-08", category_id: groceries.id), text: "R$ 40,00"
      assert_select "tbody tr:nth-child(2) td a[href=?]", transactions_path(month: "2026-07", category_id: transport.id), text: "R$ 70,00"
      assert_select "tbody tr:nth-child(3) td a[href=?]", transactions_path(uncategorized: 1, month: "2026-08"), text: "R$ 25,00"
    end

    it "keeps a category that nets zero only across months, with a R$ 0,00 total" do
      leisure = create(:category, user: user, name: "Lazer")
      transaction(-100, category: leisure, reference_month: Date.new(2026, 7, 1))
      transaction(100, category: leisure, reference_month: Date.new(2026, 8, 1))

      get reports_path(period)

      expect(rows).to include([ "Lazer", "R$ 1,00", "-R$ 1,00", "", "R$ 0,00" ])
    end

    it "hides a category whose net spending is zero in every month" do
      zeroed = create(:category, user: user, name: "Lazer")
      transaction(-900, category: zeroed, reference_month: Date.new(2026, 8, 1))
      transaction(900, category: zeroed, reference_month: Date.new(2026, 8, 1))

      get reports_path(period)

      expect(rows.map(&:first)).to eq([ "Mercado", "Transporte", "Sem categoria", "Total" ])
    end

    it "indents a subcategory row with a — prefixed name" do
      fruits = create(:category, user: user, name: "Frutas", parent: groceries)
      transaction(-100, category: fruits, reference_month: Date.new(2026, 8, 1))

      get reports_path(period)

      assert_select "tbody tr td.pl-8", text: "— Frutas"
    end

    it "links a subcategory's month cell to its own transactions" do
      fruits = create(:category, user: user, name: "Frutas", parent: groceries)
      transaction(-100, category: fruits, reference_month: Date.new(2026, 8, 1))

      get reports_path(period)

      row = css_select("tbody tr").find { |tr| tr.at_css("td.pl-8") }
      link = row.at_css("a[href='#{transactions_path(month: "2026-08", category_id: fruits.id)}']")
      expect(link).to be_present
      expect(link.text.strip).to eq("R$ 1,00")
    end

    it "shows the no-spending empty state with a link that clears the filter when the period has no spending" do
      get reports_path(from: "2026-01", to: "2026-03")

      expect(response).to have_http_status(:ok)
      assert_select "[data-component=empty-state]" do
        assert_select "p", text: "Nenhum gasto no período"
        assert_select "a[href=?]", reports_path(view: "table"), text: "Limpar filtros"
      end
      assert_select "table", count: 0
    end

    it "shows the no-spending empty state when the period only has a transfer" do
      transaction(-500, category: Category.find_by!(user: user, name: "Transferência"), reference_month: Date.new(2026, 10, 1))

      get reports_path(from: "2026-10", to: "2026-10")

      assert_select "[data-component=empty-state] p", text: "Nenhum gasto no período"
    end

    it "redirects a visitor without a session to the login page" do
      delete session_path

      get reports_path

      expect(response).to have_http_status(:found)
      expect(response).to redirect_to(new_session_path)
    end
  end

  describe "GET /reports filter form" do
    let!(:fruits) { create(:category, user: user, name: "Frutas", parent: groceries) }
    let!(:transfer) { create(:category, user: user, name: "Transferência", kind: "transfer") }

    before do
      transport
      transaction(-1000, category: groceries, reference_month: Date.new(2026, 8, 1))
    end

    def checkbox(value) = css_select("input[type=checkbox][name='category_ids[]'][value='#{value}']").first

    it "has month fields De and Até, the Categorias panel, Filtrar and Limpar filtros in a GET form" do
      get reports_path(from: "2026-07", to: "2026-09")

      assert_select "form[action=?][method=get]", reports_path do
        assert_select "label[for=from]", text: "De"
        assert_select "input[type=month][name=from][value=?]", "2026-07"
        assert_select "label[for=to]", text: "Até"
        assert_select "input[type=month][name=to][value=?]", "2026-09"
        assert_select "button[type=button][aria-controls=report_categories]", text: "Categorias"
        assert_select "input[type=submit][value=?]", "Filtrar"
        assert_select "a[href=?]", reports_path(view: "table"), text: "Limpar filtros"
        assert_select "input[type=hidden][name=view][value=table]"
      end
    end

    it "offers only the user's expense categories, parents then subcategories, and Sem categoria" do
      create(:category, name: "Categoria alheia")

      get reports_path(from: "2026-07", to: "2026-09")

      labels = css_select("#report_categories label").map { |label| label.text.strip }
      expect(labels).to eq([ "Mercado", "Frutas", "Transporte", "Sem categoria" ])
      expect(checkbox(transfer.id)).to be_nil
      expect(checkbox("none")).to be_present
    end

    it "checks only the valid chosen categories" do
      other = create(:category, name: "Categoria alheia")

      get reports_path(from: "2026-07", to: "2026-09", category_ids: [ groceries.id.to_s, "none", other.id.to_s, transfer.id.to_s ])

      expect(checkbox(groceries.id)["checked"]).to eq("checked")
      expect(checkbox("none")["checked"]).to eq("checked")
      expect(checkbox(fruits.id)["checked"]).to be_nil
      expect(checkbox(transport.id)["checked"]).to be_nil
    end

    it "fills De and Até with the swapped period" do
      get reports_path(from: "2026-09", to: "2026-07")

      assert_select "input[name=from][value=?]", "2026-07"
      assert_select "input[name=to][value=?]", "2026-09"
    end

    it "fills De with the adjusted month when the range is longer than 24 months" do
      get reports_path(from: "2023-01", to: "2026-09")

      assert_select "input[name=from][value=?]", "2024-10"
      expect(css_select("thead th").size).to eq(26)
    end

    it "answers 200 with the default period for a malformed month" do
      travel_to Date.new(2026, 10, 4) do
        get reports_path(from: "lixo", to: "2026-13")
      end

      expect(response).to have_http_status(:ok)
      assert_select "input[name=from][value=?]", "2025-09"
      assert_select "input[name=to][value=?]", "2026-08"
    end

    it "keeps the chart view in the hidden field and in Limpar filtros" do
      get reports_path(from: "2026-07", to: "2026-09", view: "chart")

      assert_select "form input[type=hidden][name=view][value=chart]"
      assert_select "form a[href=?]", reports_path(view: "chart"), text: "Limpar filtros"
    end
  end

  describe "GET /reports view modes" do
    let(:produce) { create(:category, user: user, name: "Hortifruti", parent: groceries) }
    let(:fallback) { "Ative o JavaScript para ver o gráfico ou use o modo Tabela." }

    before do
      transaction(-1000, category: groceries, reference_month: Date.new(2026, 7, 1))
      transaction(-700, category: produce, reference_month: Date.new(2026, 8, 1))
      transaction(-2000, category: transport, reference_month: Date.new(2026, 8, 1))
    end

    def chart_data(kind)
      JSON.parse(css_select("[data-controller=chart][data-chart-kind-value=#{kind}]").first["data-chart-data-value"])
    end

    def expected_chart(params)
      filter = ReportFilter.new(user, **params)
      chart = ReportChart.new(ReportHistory.new(user, filter))
      { "composition" => JSON.parse(chart.composition.to_json), "evolution" => JSON.parse(chart.evolution.to_json) }
    end

    it "links Tabela and Gráfico, marking the table as current by default" do
      get reports_path(from: "2026-07", to: "2026-08")

      assert_select "[role=group] a[aria-current=page]", text: "Tabela"
      assert_select "[role=group] a:not([aria-current])", text: "Gráfico"
      assert_select "table"
      assert_select "[data-controller=chart]", count: 0
    end

    it "shows the table for an unknown view" do
      get reports_path(from: "2026-07", to: "2026-08", view: "pizza")

      assert_select "[role=group] a[aria-current=page]", text: "Tabela"
      assert_select "table"
    end

    it "switches the view keeping the effective period and the valid categories" do
      get reports_path(from: "2026-08", to: "2026-07", category_ids: [ groceries.id.to_s, "999999", "none" ])

      assert_select "[role=group] a[href=?]", reports_path(from: "2026-07", to: "2026-08", category_ids: [ groceries.id.to_s, "none" ], view: "chart"), text: "Gráfico"
      assert_select "[role=group] a[href=?]", reports_path(from: "2026-07", to: "2026-08", category_ids: [ groceries.id.to_s, "none" ], view: "table"), text: "Tabela"
    end

    it "shows both charts with the embedded data and no table in chart view" do
      params = { from: "2026-07", to: "2026-08", view: "chart" }

      get reports_path(params)

      assert_select "[role=group] a[aria-current=page]", text: "Gráfico"
      assert_select "table", count: 0
      assert_select "h2", text: "Gasto por categoria no período"
      assert_select "h2", text: "Evolução do gasto por categoria"
      expect(chart_data("composition")).to eq(expected_chart(params)["composition"])
      expect(chart_data("evolution")).to eq(expected_chart(params)["evolution"])
      expect(chart_data("composition")).to eq(
        "labels" => [ "Transporte", "Mercado" ],
        "values" => [ 2000, 1700 ],
        "breakdowns" => [ [], [ { "label" => "Mercado", "cents" => 1000 }, { "label" => "Hortifruti", "cents" => 700 } ] ],
        "others" => false
      )
    end

    it "shows the fallback text inside each chart" do
      get reports_path(from: "2026-07", to: "2026-08", view: "chart")

      assert_select "[data-controller=chart] p", text: fallback, count: 2
    end

    it "keeps the chart view in the filter form" do
      get reports_path(from: "2026-07", to: "2026-08", view: "chart")

      assert_select "form input[type=hidden][name=view][value=chart]"
    end

    it "shows the no-spending empty state without charts in chart view" do
      get reports_path(from: "2026-01", to: "2026-02", view: "chart")

      assert_select "[data-component=empty-state] p", text: "Nenhum gasto no período"
      assert_select "[data-controller=chart]", count: 0
    end
  end

  describe "GET /reports without transactions" do
    it "shows the empty state with a link to import, even when another user has transactions" do
      create(:transaction, reference_month: month)

      get reports_path

      assert_select "[data-component=empty-state]" do
        assert_select "p", text: "Nenhuma transação importada"
        assert_select "a[href=?]", new_import_path, text: "Importar arquivo"
      end
      assert_select "table", count: 0
    end
  end

  describe "navigation" do
    it "links Relatórios to the history and marks it current on the history and monthly pages" do
      get accounts_path
      assert_select "nav a[href=?]:not([aria-current])", reports_path, text: "Relatórios"

      get reports_path
      assert_select "nav a[href=?][aria-current=page]", reports_path, text: "Relatórios"

      get report_path("2026-08")
      assert_select "nav a[href=?][aria-current=page]", reports_path, text: "Relatórios"
    end
  end
end
