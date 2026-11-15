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

  describe "GET /transactions?category_id=none" do
    let(:category) { create(:category, user: user, name: "Alimentação") }

    it "lists only the uncategorized transactions, titled Sem categoria" do
      transaction(description: "SEM CATEGORIA")
      transaction(description: "CATEGORIZADA", category: category, category_source: "manual")

      get transactions_path(category_id: "none")

      expect(rows.map { |row| row[1] }).to eq([ "SEM CATEGORIA" ])
      assert_select "h1", text: "Sem categoria"
    end

    it "does not show the Todas and Sem categoria buttons above the filters" do
      transaction

      get transactions_path

      assert_select "a", text: "Todas", count: 0
      assert_select "a", text: "Sem categoria", count: 0
    end

    it "selects Sem categoria for uncategorized=1 and lists only uncategorized transactions" do
      transaction(description: "SEM CATEGORIA")
      transaction(description: "CATEGORIZADA", category: category, category_source: "manual")

      get transactions_path(uncategorized: 1)

      assert_select "select#category_id option[selected][value=?]", "none"
      expect(rows.map { |row| row[1] }).to eq([ "SEM CATEGORIA" ])
    end

    it "combines with the other filters" do
      other_account = create(:account, user: user, name: "XP")
      transaction(description: "UBER TRIP")
      create(:transaction, import: import, account: other_account, description: "UBER EATS")
      transaction(description: "UBER BLACK", category: category, category_source: "manual")

      get transactions_path(category_id: "none", account_id: account.id, description: "uber")

      expect(rows.map { |row| row[1] }).to eq([ "UBER TRIP" ])
    end

    it "keeps category_id=none, per_page and the other filters in the next page link" do
      create_list(:transaction, 12, import: import, account: account, description: "UBER TRIP")
      filters = { "category_id" => "none", "description" => "uber", "per_page" => "10" }

      get transactions_path(filters)

      href = css_select("a[rel=next]").first["href"]
      expect(Rack::Utils.parse_nested_query(URI(href).query)).to eq(filters.merge("page" => "2"))
    end

    it "shows Tudo categorizado when nothing is left and no other filter is filled" do
      transaction(category: category, category_source: "manual")

      get transactions_path(category_id: "none")

      assert_select "[data-component=empty-state] *", text: /Tudo categorizado/
    end

    it "shows Nenhuma transação encontrada para os filtros when another filter is filled" do
      transaction(description: "PADARIA")

      get transactions_path(category_id: "none", description: "uber")

      assert_select "[data-component=empty-state] *", text: /Nenhuma transação encontrada para os filtros/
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

  describe "search filters" do
    let(:food) { create(:category, user: user, name: "Alimentação") }
    let(:market) { create(:category, user: user, name: "Mercado", parent: food) }
    let(:xp) { create(:account, user: user, name: "XP") }
    let(:xp_import) { create(:import, account: xp) }

    def descriptions = rows.map(&:second)

    def xp_transaction(**attributes)
      create(:transaction, import: xp_import, account: xp, **attributes)
    end

    it "filters by description ignoring case and accents" do
      transaction(description: "UBER TRIP")
      transaction(description: "CAFÉ DA ESQUINA")
      transaction(description: "Padaria")

      get transactions_path(description: "uber")
      expect(descriptions).to eq([ "UBER TRIP" ])

      get transactions_path(description: "cafe")
      expect(descriptions).to eq([ "CAFÉ DA ESQUINA" ])
    end

    it "ignores a blank description" do
      transaction(description: "UBER TRIP")
      transaction(description: "Padaria")

      get transactions_path(description: "   ")

      expect(descriptions).to contain_exactly("UBER TRIP", "Padaria")
    end

    it "filters by account" do
      transaction(description: "NUBANK COMPRA")
      xp_transaction(description: "XP COMPRA")

      get transactions_path(account_id: xp.id)

      expect(descriptions).to eq([ "XP COMPRA" ])
    end

    it "lists the parent category with its subcategories and a subcategory alone" do
      transaction(description: "NO PAI", category: food, category_source: "manual")
      transaction(description: "NA SUB", category: market, category_source: "manual")
      transaction(description: "SEM CATEGORIA")

      get transactions_path(category_id: food.id)
      expect(descriptions).to contain_exactly("NO PAI", "NA SUB")

      get transactions_path(category_id: market.id)
      expect(descriptions).to eq([ "NA SUB" ])
    end

    it "lists only the parent's own transactions when it has no subcategories" do
      alone = create(:category, user: user, name: "Lazer")
      transaction(description: "CINEMA", category: alone, category_source: "manual")
      transaction(description: "NO PAI", category: food, category_source: "manual")

      get transactions_path(category_id: alone.id)

      expect(descriptions).to eq([ "CINEMA" ])
    end

    it "responds 200 with an empty list for another user's or a missing account and category" do
      create(:user)
      stranger = create(:user)
      create(:user)
      stranger_account = create(:account, user: stranger)
      stranger_category = create(:category, user: stranger)
      create(:transaction, import: create(:import, account: stranger_account), account: stranger_account,
                           category: stranger_category, category_source: "manual", description: "DE OUTRA PESSOA")
      transaction(description: "MINHA")

      [ { account_id: stranger_account.id }, { category_id: stranger_category.id },
        { account_id: 0 }, { category_id: 0 } ].each do |filter|
        get transactions_path(filter)

        expect(response).to have_http_status(:ok)
        expect(rows).to be_empty
      end
    end

    it "never lists another user's transactions, whatever the filters" do
      create(:user)
      stranger = create(:user)
      create(:user)
      stranger_account = create(:account, user: stranger)
      create(:transaction, import: create(:import, account: stranger_account), account: stranger_account,
                           description: "UBER TRIP", occurred_on: Date.new(2026, 9, 10), reference_month: Date.new(2026, 9, 1))
      transaction(description: "UBER TRIP", occurred_on: Date.new(2026, 9, 10), reference_month: Date.new(2026, 9, 1))

      get transactions_path(description: "uber", from: "2026-09-01", to: "2026-09-30", month: "2026-09", uncategorized: 1)
      expect(rows.size).to eq(1)
      expect(rows.first[2]).to eq("Nubank")

      get transactions_path(description: "uber")
      expect(rows.map { |row| row[2] }).to eq([ "Nubank" ])
    end

    it "filters by an inclusive from and to range on the occurrence date" do
      transaction(description: "DIA 01", occurred_on: Date.new(2026, 9, 1))
      transaction(description: "DIA 10", occurred_on: Date.new(2026, 9, 10))
      transaction(description: "DIA 20", occurred_on: Date.new(2026, 9, 20))

      get transactions_path(from: "2026-09-10")
      expect(descriptions).to eq([ "DIA 20", "DIA 10" ])

      get transactions_path(to: "2026-09-10")
      expect(descriptions).to eq([ "DIA 10", "DIA 01" ])

      get transactions_path(from: "2026-09-10", to: "2026-09-10")
      expect(descriptions).to eq([ "DIA 10" ])
    end

    it "ignores an invalid from or to and responds 200 with an empty list when from is after to" do
      transaction(description: "DIA 10", occurred_on: Date.new(2026, 9, 10))

      get transactions_path(from: "10/09/2026", to: "2026-02-30")
      expect(descriptions).to eq([ "DIA 10" ])

      get transactions_path(from: "2026-09-20", to: "2026-09-01")
      expect(response).to have_http_status(:ok)
      expect(rows).to be_empty
    end

    it "combines the filters with each other, with uncategorized and with month" do
      transaction(description: "UBER MATCH", occurred_on: Date.new(2026, 9, 10), reference_month: Date.new(2026, 9, 1))
      transaction(description: "UBER CATEGORIZADA", occurred_on: Date.new(2026, 9, 10), reference_month: Date.new(2026, 9, 1),
                  category: food, category_source: "manual")
      transaction(description: "UBER OUTRO MES", occurred_on: Date.new(2026, 9, 10), reference_month: Date.new(2026, 10, 1))
      transaction(description: "UBER FORA DO PERIODO", occurred_on: Date.new(2026, 8, 31), reference_month: Date.new(2026, 9, 1))
      xp_transaction(description: "UBER OUTRA CONTA", occurred_on: Date.new(2026, 9, 10), reference_month: Date.new(2026, 9, 1))

      get transactions_path(uncategorized: 1, month: "2026-09", account_id: account.id, description: "uber",
                            from: "2026-09-01", to: "2026-09-30")

      expect(descriptions).to eq([ "UBER MATCH" ])
    end

    it "orders by occurrence date descending and breaks ties by id descending" do
      transaction(description: "ANTIGA", occurred_on: Date.new(2026, 9, 1))
      transaction(description: "PRIMEIRA DO DIA", occurred_on: Date.new(2026, 9, 10))
      transaction(description: "SEGUNDA DO DIA", occurred_on: Date.new(2026, 9, 10))

      get transactions_path

      expect(descriptions).to eq([ "SEGUNDA DO DIA", "PRIMEIRA DO DIA", "ANTIGA" ])
    end
  end

  describe "per page" do
    before { create_list(:transaction, 105, import: import, account: account) }

    it "shows up to 10, 20, 50 or 100 rows for the allowed per_page values" do
      counts = [ 10, 20, 50, 100 ].to_h do |per_page|
        get transactions_path(per_page: per_page)
        [ per_page, rows.size ]
      end

      expect(counts).to eq(10 => 10, 20 => 20, 50 => 50, 100 => 100)
    end

    it "shows 20 rows when per_page is missing or not one of the options" do
      counts = [ nil, "7", "abc", "1000", "" ].map do |per_page|
        get transactions_path(per_page: per_page)
        rows.size
      end

      expect(counts).to eq([ 20, 20, 20, 20, 20 ])
    end

    it "keeps per_page and the filters in the pagination links" do
      create_list(:transaction, 25, import: import, account: account, description: "UBER TRIP")

      get transactions_path(per_page: 10, description: "uber", account_id: account.id)

      assert_select "a[rel=next][href*=?]", "per_page=10"
      assert_select "a[rel=next][href*=?]", "description=uber"
      assert_select "a[rel=next][href*=?]", "account_id=#{account.id}"
    end

    it "keeps every active filter and per_page in the next page link" do
      category = create(:category, user: user)
      create_list(:transaction, 12, import: import, account: account, description: "UBER TRIP", category: category,
                  category_source: "manual", occurred_on: Date.new(2026, 9, 10), reference_month: Date.new(2026, 9, 1))
      filters = { "category_id" => category.id.to_s, "account_id" => account.id.to_s, "description" => "uber",
                  "from" => "2026-09-01", "to" => "2026-09-30", "month" => "2026-09", "per_page" => "10" }

      get transactions_path(filters)

      href = css_select("a[rel=next]").first["href"]
      expect(Rack::Utils.parse_nested_query(URI(href).query)).to eq(filters.merge("page" => "2"))
    end

    it "keeps uncategorized in the next page link" do
      create_list(:transaction, 12, import: import, account: account)

      get transactions_path(uncategorized: 1, per_page: 10)

      href = css_select("a[rel=next]").first["href"]
      expect(Rack::Utils.parse_nested_query(URI(href).query)).to eq("uncategorized" => "1", "per_page" => "10", "page" => "2")
    end

    it "shows the remaining rows on the last page" do
      get transactions_path(per_page: 50, page: 3)

      expect(rows.size).to eq(5)
    end

    it "responds 200 with no rows past the last page" do
      get transactions_path(per_page: 100, page: 3)

      expect(response).to have_http_status(:ok)
      expect(rows).to be_empty
    end
  end

  describe "filter form" do
    let(:food) { create(:category, user: user, name: "Alimentação") }
    let(:market) { create(:category, user: user, name: "Mercado", parent: food) }

    it "shows a GET form that submits itself on change, with the filter fields and the Limpar filtros link" do
      transaction

      get transactions_path

      assert_select "form[method=get][action=?][data-controller=auto-submit][data-turbo-action=replace]", transactions_path do
        assert_select "label[for=category_id]", text: "Categoria"
        assert_select "label[for=account_id]", text: "Conta"
        assert_select "label[for=description]", text: "Descrição"
        assert_select "label[for=from]", text: "De"
        assert_select "label[for=to]", text: "Até"
        assert_select "label[for=per_page]", text: "Por página"
        assert_select "input[type=text][name=description]"
        assert_select "input[type=date][name=from]"
        assert_select "input[type=date][name=to]"
        assert_select "input[type=submit], button", count: 0
        assert_select "select[data-action=?]", "change->auto-submit#submit", count: 3
        assert_select "input[type=date][data-action=?]", "change->auto-submit#submit", count: 2
        assert_select "input#description[data-action=?]", "input->auto-submit#debouncedSubmit"
        assert_select "a[href=?]", transactions_path, text: "Limpar filtros"
      end
    end

    it "shows the form even when the user has no transactions" do
      get transactions_path

      assert_select "form[method=get][action=?]", transactions_path
    end

    it "offers the user's categories with subcategories marked and the user's accounts by name" do
      create(:category, user: user, name: "Outra")
      market
      create(:category, name: "Categoria alheia")
      create(:account, user: user, name: "XP")
      create(:account, name: "Conta alheia")
      transaction

      get transactions_path

      category_options = css_select("select#category_id option").map(&:text)
      account_options = css_select("select#account_id option").map(&:text)
      expect(category_options.map(&:strip)).to eq([ "Todas", "Sem categoria", "Alimentação", "— Mercado", "Outra" ])
      expect(account_options.map(&:strip)).to eq([ "Todas", "Nubank", "XP" ])
    end

    it "offers exactly 10, 20, 50 and 100 per page and selects 20 by default" do
      transaction

      get transactions_path

      expect(css_select("select#per_page option").map(&:text)).to eq([ "10", "20", "50", "100" ])
      assert_select "select#per_page option[selected]", count: 1
      assert_select "select#per_page option[selected][value=?]", "20"
    end

    it "selects the chosen per page, falling back to 20 for an invalid value" do
      transaction

      get transactions_path(per_page: 50)
      assert_select "select#per_page option[selected][value=?]", "50"

      get transactions_path(per_page: 7)
      assert_select "select#per_page option[selected][value=?]", "20"
    end

    it "fills the form with the filtered values" do
      other_account = create(:account, user: user, name: "XP")
      transaction

      get transactions_path(category_id: market.id, account_id: other_account.id, description: "uber", from: "2026-09-01", to: "2026-09-30")

      assert_select "select#category_id option[selected][value=?]", market.id.to_s
      assert_select "select#account_id option[selected][value=?]", other_account.id.to_s
      assert_select "input#description[value=?]", "uber"
      assert_select "input#from[value=?]", "2026-09-01"
      assert_select "input#to[value=?]", "2026-09-30"
    end

    it "keeps month in the form as a hidden field and carries the uncategorized queue in the category select" do
      transaction

      get transactions_path(uncategorized: 1, month: "2026-09")

      assert_select "form[method=get] input[type=hidden][name=month][value=?]", "2026-09"
      assert_select "form[method=get] input[type=hidden][name=uncategorized]", count: 0
      assert_select "select#category_id option[selected][value=?]", "none"
    end

    it "does not add hidden uncategorized or month fields on the full list" do
      transaction

      get transactions_path

      assert_select "form[method=get] input[type=hidden][name=uncategorized]", count: 0
      assert_select "form[method=get] input[type=hidden][name=month]", count: 0
    end

    it "points Limpar filtros to the full list even when the uncategorized queue is active" do
      transaction

      get transactions_path(category_id: "none", description: "uber")

      assert_select "form a[href=?]", transactions_path, text: "Limpar filtros"
    end

    it "drops month, per_page and every filter in Limpar filtros" do
      transaction

      get transactions_path(month: "2026-09", per_page: 50, description: "uber")

      assert_select "form a[href=?]", transactions_path, text: "Limpar filtros"
    end

    it "calls a filled invalid from an active filter when the list is empty" do
      get transactions_path(from: "10/09/2026")

      assert_select "[data-component=empty-state] *", text: /Nenhuma transação encontrada para os filtros/
    end

    it "does not carry the current page into the form, so submitting it shows page 1" do
      create_list(:transaction, 25, import: import, account: account)

      get transactions_path(per_page: 10, page: 2)

      assert_select "form[method=get] input[name=page]", count: 0
    end

    it "shows Nenhuma transação encontrada para os filtros with Limpar filtros when active filters match nothing" do
      transaction(description: "Padaria")

      get transactions_path(description: "uber")

      assert_select "[data-component=empty-state]" do
        assert_select "*", text: /Nenhuma transação encontrada para os filtros/
        assert_select "a[href=?]", transactions_path, text: "Limpar filtros"
      end
      assert_select "table", count: 0
    end

    it "shows the filters message when the page is past the last one with filters active" do
      transaction(description: "Uber")

      get transactions_path(description: "uber", page: 5)

      assert_select "[data-component=empty-state] *", text: /Nenhuma transação encontrada para os filtros/
    end

    it "shows the plain Nenhuma transação encontrada with the import link when there are no filters" do
      get transactions_path

      assert_select "[data-component=empty-state]" do
        assert_select "p", text: "Nenhuma transação encontrada"
        assert_select "a[href=?]", new_import_path, text: "Importar arquivo"
        assert_select "a", text: "Limpar filtros", count: 0
      end
    end

    it "shows the plain message past the last page when no filter is active" do
      transaction

      get transactions_path(page: 5)

      assert_select "[data-component=empty-state] p", text: "Nenhuma transação encontrada"
    end

    it "ignores a blank description and does not call it an active filter" do
      get transactions_path(description: "   ")

      assert_select "[data-component=empty-state] p", text: "Nenhuma transação encontrada"
    end

    it "keeps the Tudo categorizado message in the empty queue" do
      get transactions_path(uncategorized: 1)

      assert_select "[data-component=empty-state] *", text: /Tudo categorizado/
    end
  end

  describe "categorization modal" do
    it "shows a Categorizar button per row carrying the url, description and current category, and no inline select" do
      current = create(:category, user: user, name: "Mercado")
      row_transaction = transaction(description: "MERCADO CENTRAL", category: current, category_source: "manual")

      get transactions_path

      button = css_select("tbody tr#transaction_#{row_transaction.id} button").find { |node| node.text.strip == "Categorizar" }
      expect(button["data-url"]).to eq(transaction_path(row_transaction))
      expect(button["data-description"]).to eq("MERCADO CENTRAL")
      expect(button["data-category-id"]).to eq(current.id.to_s)
      expect(css_select("tbody select")).to be_empty
    end

    it "renders one dialog with the category, pattern and the two option checkboxes" do
      transaction

      get transactions_path(uncategorized: 1)

      assert_select "dialog" do
        assert_select "label", text: "Categoria"
        assert_select "select[name=?]", "transaction[category_id]"
        assert_select "label", text: "Padrão"
        assert_select "input[type=text][name=?]", "transaction[pattern]"
        assert_select "label", text: "Criar regra"
        assert_select "input[type=checkbox][name=?]", "transaction[create_rule]"
        assert_select "label", text: "Aplicar às outras transações sem categoria com o mesmo padrão"
        assert_select "input[type=checkbox][name=?]", "transaction[apply_to_similar]"
        assert_select "input[type=submit][value=?]", "Salvar"
        assert_select "input[type=hidden][name=queue][value=?]", "1"
        assert_select "#categorization_errors"
      end
      assert_select "dialog", count: 1
    end

    it "does not send queue from the dialog outside the queue" do
      transaction

      get transactions_path

      assert_select "dialog input[name=queue]", count: 0
    end
  end

  it "offers every category of the user, of any kind, and no one else's" do
    create(:category, user: user, name: "Mercado")
    create(:category, user: user, name: "Transferência", kind: "transfer")
    create(:category, user: user, name: "Receita", kind: "income")
    create(:category, name: "Categoria alheia")
    transaction

    get transactions_path

    options = css_select("dialog select#categorization_category_id option").map(&:text)
    expect(options).to include("Mercado", "Transferência", "Receita")
    expect(options).not_to include("Categoria alheia")
  end

  it "lists subcategories grouped right after their parent, prefixed with — " do
    groceries = create(:category, user: user, name: "Mercado")
    create(:category, user: user, name: "Frutas", parent: groceries)
    transaction

    get transactions_path

    options = css_select("dialog select#categorization_category_id option").map(&:text)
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

    it "removes the row from the queue and no longer offers a rule" do
      pending_one = transaction(description: "Transferência enviada pelo Pix - FULANO DE TAL - BANCO EXEMPLO")

      categorize(pending_one, groceries, queue: "1")

      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(stream("remove", "transaction_#{pending_one.id}")).to be_present
      expect(stream("update", "rule_offer")).to be_nil
      expect(response.body).not_to include("Criar regra para")
    end

    describe "with the rule and bulk apply options" do
      def assign(transaction, create_rule:, apply_to_similar:, pattern: "UBER", category: groceries, **extra)
        patch transaction_path(transaction), as: :turbo_stream, params: {
          transaction: { category_id: category.id, create_rule: create_rule, apply_to_similar: apply_to_similar, pattern: pattern }, **extra
        }
      end

      let(:pending_one) { transaction(description: "UBER TRIP") }

      it "only categorizes when both options are off" do
        expect { assign(pending_one, create_rule: "0", apply_to_similar: "0") }
          .to not_change(CategoryRule, :count).and not_have_enqueued_job(ApplyCategoryToMatchingJob)

        expect(pending_one.reload.slice(:category_id, :category_source)).to eq("category_id" => groceries.id, "category_source" => "manual")
        expect(stream("update", "flash_area")).to be_nil
      end

      it "creates the rule with the chosen pattern and category when Criar regra is on" do
        expect { assign(pending_one, create_rule: "1", apply_to_similar: "0") }
          .to change { user.category_rules.where(pattern: "UBER", category: groceries).count }.by(1)
          .and not_have_enqueued_job(ApplyCategoryToMatchingJob)
      end

      it "enqueues the bulk job and announces it when Aplicar is on, without creating a rule" do
        expect { assign(pending_one, create_rule: "0", apply_to_similar: "1") }
          .to not_change(CategoryRule, :count).and have_enqueued_job(ApplyCategoryToMatchingJob).with(user, "UBER", groceries)

        notice = stream("update", "flash_area").at_css("template")
        expect(notice.text.strip).to eq("Transação categorizada. As demais estão sendo atualizadas em segundo plano.")
      end

      it "does both when both options are on" do
        expect { assign(pending_one, create_rule: "1", apply_to_similar: "1") }
          .to change(CategoryRule, :count).by(1).and have_enqueued_job(ApplyCategoryToMatchingJob)
      end

      it "responds 422 on a duplicate pattern without categorizing, creating a rule or enqueuing" do
        create(:category_rule, user: user, category: groceries, pattern: "uber")

        expect { assign(pending_one, create_rule: "1", apply_to_similar: "1") }
          .to not_change(CategoryRule, :count).and not_have_enqueued_job(ApplyCategoryToMatchingJob)

        expect(response).to have_http_status(:unprocessable_content)
        expect(stream("update", "categorization_errors").at_css("template").text.strip).to eq("Padrão já está em uso")
        expect(pending_one.reload.category_id).to be_nil
      end

      it "responds 422 on a blank pattern without categorizing or enqueuing" do
        expect { assign(pending_one, create_rule: "0", apply_to_similar: "1", pattern: " ") }
          .to not_have_enqueued_job(ApplyCategoryToMatchingJob)

        expect(response).to have_http_status(:unprocessable_content)
        expect(stream("update", "categorization_errors").at_css("template").text.strip).to eq("Padrão não pode ficar em branco")
        expect(pending_one.reload.category_id).to be_nil
      end

      it "redirects back with the error as an alert without Turbo" do
        create(:category_rule, user: user, category: groceries, pattern: "uber")

        patch transaction_path(pending_one), params: {
          transaction: { category_id: groceries.id, create_rule: "1", apply_to_similar: "0", pattern: "UBER" }, queue: "1"
        }

        expect(response).to have_http_status(:see_other)
        expect(response).to redirect_to(transactions_path(uncategorized: 1))
        expect(flash[:alert]).to eq("Padrão já está em uso")
      end
    end

    it "overwrites a rule category outside the queue and replaces the row" do
      by_rule = transaction(description: "MERCADO", category: create(:category, user: user), category_source: "rule")

      categorize(by_rule, groceries)

      expect(by_rule.reload.slice(:category_id, :category_source)).to eq("category_id" => groceries.id, "category_source" => "manual")
      row = stream("replace", "transaction_#{by_rule.id}").at_css("template tr#transaction_#{by_rule.id}")
      expect(row.css("td").first(2).map { |cell| cell.text.strip }).to eq([ by_rule.occurred_on.strftime("%d/%m/%Y"), "MERCADO" ])
      expect(row.at_css("td:nth-child(5)").text).to include("Mercado")
      expect(row.at_css("button[data-category-id='#{groceries.id}']")).to be_present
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

  describe "DELETE /transactions/:id" do
    it "deletes the transaction and goes back to the filtered list" do
      record = transaction(description: "UBER TRIP")
      filtered = transactions_path(description: "uber", page: 2)

      expect { delete transaction_path(record), headers: { "HTTP_REFERER" => filtered } }.to change(Transaction, :count).by(-1)

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(filtered)
      expect(flash[:notice]).to eq("Transação apagada")
    end

    it "redirects to the list when there is no referer" do
      record = transaction

      delete transaction_path(record)

      expect(response).to redirect_to(transactions_path)
    end

    it "asks for confirmation from the list before deleting" do
      record = transaction(description: "UBER TRIP")

      get transactions_path

      assert_select "##{ActionView::RecordIdentifier.dom_id(record)} form[action=?][data-turbo-confirm=?]",
        transaction_path(record), "Apagar a transação UBER TRIP?" do
        assert_select "input[name=_method][value=delete]"
        assert_select "button", text: "Apagar"
      end
    end

    it "responds 404 for another user's transaction without deleting it" do
      record = create(:transaction)

      expect { delete transaction_path(record) }.not_to change(Transaction, :count)

      expect(response).to have_http_status(:not_found)
    end
  end
end
