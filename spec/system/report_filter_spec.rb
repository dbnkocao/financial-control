require "rails_helper"

RSpec.describe "Report filter", type: :system do
  it "opens the Categorias panel, filters by a parent and keeps it checked" do
    user = create(:user)
    account = create(:account, user: user)
    import = create(:import, account: account)
    groceries = create(:category, user: user, name: "Mercado")
    produce = create(:category, user: user, name: "Hortifruti", parent: groceries)
    transport = create(:category, user: user, name: "Transporte")
    [ [ groceries, -1000 ], [ produce, -200 ], [ transport, -300 ] ].each do |category, cents|
      create(:transaction, import: import, account: account, category: category, category_source: "rule",
        amount_cents: cents, reference_month: Date.new(2026, 8, 1))
    end
    sign_in_as user

    visit reports_path(from: "2026-08", to: "2026-08")
    expect(page).to have_no_field("Mercado", visible: :visible)

    within("form[action='#{reports_path}']") do
      find("button", text: "Categorias").click
      check "Mercado"
      click_on "Filtrar"
    end

    expect(page).to have_current_path(/category_ids%5B%5D=#{groceries.id}/)
    expect(page.all("tbody tr").map { |row| row.all("th, td").first.text }).to eq([ "Mercado", "— Hortifruti", "Total" ])
    expect(page.all("tbody tr").last.all("td").last.text).to eq("R$ 12,00")

    within("form[action='#{reports_path}']") do
      find("button", text: "Categorias").click
      expect(page).to have_checked_field("Mercado")
      expect(page).to have_unchecked_field("Transporte")
    end
  end
end
