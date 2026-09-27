require "rails_helper"

RSpec.describe "Transactions", type: :request do
  let(:user) { create(:user) }
  let(:account) { create(:account, user: user, name: "Nubank") }
  let(:import) { create(:import, account: account) }

  before { sign_in_as user }

  def transaction(**attributes)
    create(:transaction, import: import, account: account, **attributes)
  end

  def rows
    css_select("tbody tr").map { |row| row.css("td").first(4).map { |cell| cell.text.strip } }
  end

  describe "GET /transactions?uncategorized=1" do
    it "lists only the session user's uncategorized transactions, newest first, with date, description, account and amount" do
      create(:user)
      owner = create(:user)
      create(:user)
      owner_account = create(:account, user: owner, name: "Cartão XP", kind: "xp_card")
      owner_import = create(:import, account: owner_account)
      create(:transaction, import: owner_import, account: owner_account, occurred_on: Date.new(2026, 8, 3),
                           description: "PADARIA MODELO", amount_cents: -6500)
      create(:transaction, import: owner_import, account: owner_account, occurred_on: Date.new(2026, 8, 20),
                           description: "Transferência recebida", amount_cents: 123456)
      create(:transaction, import: owner_import, account: owner_account, occurred_on: Date.new(2026, 8, 25),
                           description: "MERCADO", category: create(:category, user: owner), category_source: "manual")
      transaction(description: "De outra pessoa")
      sign_in_as owner

      get transactions_path(uncategorized: 1)

      expect(rows).to eq([
        [ "20/08/2026", "Transferência recebida", "Cartão XP", "R$ 1.234,56" ],
        [ "03/08/2026", "PADARIA MODELO", "Cartão XP", "-R$ 65,00" ]
      ])
    end

    it "shows Tudo categorizado with a link to the report when nothing is left" do
      transaction(category: create(:category, user: user), category_source: "rule")

      get transactions_path(uncategorized: 1)

      assert_select "[data-component=empty-state]" do
        assert_select "*", text: /Tudo categorizado/
        assert_select "a[href=?]", root_path
      end
      assert_select "table", count: 0
    end
  end

  describe "filters" do
    let(:groceries) { create(:category, user: user, name: "Mercado") }

    before do
      transaction(description: "AGOSTO MERCADO", reference_month: Date.new(2026, 8, 1), category: groceries, category_source: "rule")
      transaction(description: "AGOSTO SEM", reference_month: Date.new(2026, 8, 1))
      transaction(description: "SETEMBRO", reference_month: Date.new(2026, 9, 1))
    end

    def descriptions = rows.map(&:second)

    it "filters by reference month" do
      get transactions_path(month: "2026-08")

      expect(descriptions).to contain_exactly("AGOSTO MERCADO", "AGOSTO SEM")
    end

    it "filters by category" do
      get transactions_path(category_id: groceries.id)

      expect(descriptions).to eq([ "AGOSTO MERCADO" ])
    end

    it "ignores a month outside the aaaa-mm format" do
      get transactions_path(month: "2026-13")

      expect(descriptions).to contain_exactly("AGOSTO MERCADO", "AGOSTO SEM", "SETEMBRO")
    end
  end

  it "offers every category of the user, of any kind, and no one else's" do
    create(:category, user: user, name: "Mercado")
    create(:category, user: user, name: "Transferência", kind: "transfer")
    create(:category, user: user, name: "Receita", kind: "income")
    create(:category, name: "Categoria alheia")
    transaction

    get transactions_path

    options = css_select("tbody select option").map(&:text)
    expect(options).to include("Mercado", "Transferência", "Receita")
    expect(options).not_to include("Categoria alheia")
  end

  it "marks the transactions link as the current page" do
    get transactions_path

    assert_select "nav a[href=?][aria-current=page]", transactions_path, text: "Transações"
  end

  it "redirects a visitor without a session to the login page" do
    delete session_path

    get transactions_path

    expect(response).to have_http_status(:found)
    expect(response).to redirect_to(new_session_path)
  end
end
