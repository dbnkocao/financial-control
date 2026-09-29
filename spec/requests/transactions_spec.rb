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
      owner_account = create(:account, user: owner, name: "Cartão XP")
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

  it "lists subcategories grouped right after their parent, prefixed with — " do
    groceries = create(:category, user: user, name: "Mercado")
    create(:category, user: user, name: "Frutas", parent: groceries)
    transaction

    get transactions_path

    options = css_select("tbody select option").map(&:text)
    expect(options.index("Mercado") + 1).to eq(options.index("— Frutas"))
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

  describe "PATCH /transactions/:id" do
    let(:groceries) { create(:category, user: user, name: "Mercado") }

    def categorize(transaction, category, **extra)
      patch transaction_path(transaction), params: { transaction: { category_id: category.id }, **extra }, as: :turbo_stream
    end

    def stream(action, target)
      Nokogiri::HTML.fragment(response.body).at_css("turbo-stream[action='#{action}'][target='#{target}']")
    end

    it "saves the category with manual source" do
      pending_one = transaction(description: "PADARIA MODELO")

      categorize(pending_one, groceries)

      expect(pending_one.reload.slice(:category_id, :category_source)).to eq("category_id" => groceries.id, "category_source" => "manual")
    end

    it "saves the chosen subcategory itself, never its parent" do
      fruits = create(:category, user: user, name: "Frutas", parent: groceries)
      pending_one = transaction(description: "FEIRA")

      categorize(pending_one, fruits)

      expect(pending_one.reload.category_id).to eq(fruits.id)
    end

    it "removes the row from the queue and offers a rule prefilled with the whole description" do
      pending_one = transaction(description: "Transferência enviada pelo Pix - FULANO DE TAL - BANCO EXEMPLO")

      categorize(pending_one, groceries, queue: "1")

      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(stream("remove", "transaction_#{pending_one.id}")).to be_present
      offer = stream("update", "rule_offer").at_css("template")
      expect(offer.text).to include("Criar regra para 'Transferência enviada pelo Pix - FULANO DE TAL - BANCO EXEMPLO'?")
      expect(offer.at_css("form[action='#{category_rules_path}'] input[name='category_rule[pattern]']")["value"])
        .to eq("Transferência enviada pelo Pix - FULANO DE TAL - BANCO EXEMPLO")
      expect(offer.at_css("select[name='category_rule[category_id]'] option[selected]")["value"]).to eq(groceries.id.to_s)
    end

    it "overwrites a rule category outside the queue and replaces the row" do
      by_rule = transaction(description: "MERCADO", category: create(:category, user: user), category_source: "rule")

      categorize(by_rule, groceries)

      expect(by_rule.reload.slice(:category_id, :category_source)).to eq("category_id" => groceries.id, "category_source" => "manual")
      row = stream("replace", "transaction_#{by_rule.id}").at_css("template tr#transaction_#{by_rule.id}")
      expect(row.css("td").first(2).map { |cell| cell.text.strip }).to eq([ by_rule.occurred_on.strftime("%d/%m/%Y"), "MERCADO" ])
      expect(row.at_css("select[name='transaction[category_id]'] option[selected]")["value"]).to eq(groceries.id.to_s)
      expect(row.at_css("input[name='queue']")).to be_nil
      expect(stream("remove", "transaction_#{by_rule.id}")).to be_nil
    end

    it "redirects with 303 back to the queue without Turbo" do
      pending_one = transaction

      patch transaction_path(pending_one), params: { transaction: { category_id: groceries.id }, queue: "1" }

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(transactions_path(uncategorized: 1))
    end

    it "redirects with 303 back to the full list without Turbo outside the queue" do
      pending_one = transaction

      patch transaction_path(pending_one), params: { transaction: { category_id: groceries.id } }

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(transactions_path)
    end

    it "responds 404 for another user's transaction and changes nothing" do
      foreign_account = create(:account)
      foreign = create(:transaction, import: create(:import, account: foreign_account), account: foreign_account)

      categorize(foreign, groceries)

      expect(response).to have_http_status(:not_found)
      expect(foreign.reload.category_id).to be_nil
    end

    it "responds 404 for another user's category and changes nothing" do
      pending_one = transaction

      categorize(pending_one, create(:category))

      expect(response).to have_http_status(:not_found)
      expect(pending_one.reload.category_id).to be_nil
    end
  end
end
