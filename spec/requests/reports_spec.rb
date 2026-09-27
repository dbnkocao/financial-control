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
end
