require "rails_helper"

RSpec.describe "Category rules", type: :request do
  let(:user) { create(:user) }
  let(:account) { create(:account, user: user) }
  let(:import) { create(:import, account: account) }
  let(:groceries) { create(:category, user: user, name: "Mercado") }

  before { sign_in_as user }

  def transaction(description, **attributes)
    create(:transaction, import: import, account: account, description: description, **attributes)
  end

  describe "POST /category_rules" do
    it "is no longer routable, since rules are created from the categorization modal" do
      expect { post "/category_rules", params: { category_rule: { pattern: "UBER", category_id: groceries.id } } }
        .not_to change(CategoryRule, :count)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /category_rules" do
    it "lists only the user's rules ordered by pattern, with the category name" do
      transfer = create(:category, user: user, name: "Transferência", kind: "transfer")
      create(:category_rule, user: user, category: transfer, pattern: "Pagamento de fatura")
      create(:category_rule, user: user, category: groceries, pattern: "Mercado Exemplo")
      create(:category_rule, user: user, category: groceries, pattern: "Atacado Modelo")
      create(:category_rule, pattern: "Regra alheia")

      get category_rules_path

      rows = css_select("tbody tr").map { |row| row.css("td").first(2).map { |cell| cell.text.strip } }
      expect(rows).to eq([
        [ "Atacado Modelo", "Mercado" ],
        [ "Mercado Exemplo", "Mercado" ],
        [ "Pagamento de fatura", "Transferência" ]
      ])
    end
  end

  describe "PATCH /category_rules/:id" do
    it "saves the pattern and category and redirects without touching transactions" do
      rule = create(:category_rule, user: user, category: groceries, pattern: "SUPERMERCADO")
      categorized = transaction("SUPERMERCADO EXEMPLO", category: groceries, category_source: "rule")
      pending_one = transaction("PADARIA MODELO")
      bakery = create(:category, user: user, name: "Padaria")

      patch category_rule_path(rule), params: { category_rule: { pattern: "PADARIA", category_id: bakery.id } }

      expect(rule.reload.slice(:pattern, :category_id)).to eq("pattern" => "PADARIA", "category_id" => bakery.id)
      expect(response).to have_http_status(:found)
      expect(response).to redirect_to(category_rules_path)
      expect(categorized.reload.slice(:category_id, :category_source)).to eq("category_id" => groceries.id, "category_source" => "rule")
      expect(pending_one.reload.category_id).to be_nil
    end

    it "responds 404 for another user's category and changes nothing" do
      rule = create(:category_rule, user: user, category: groceries, pattern: "SUPERMERCADO")

      patch category_rule_path(rule), params: { category_rule: { pattern: "PADARIA", category_id: create(:category).id } }

      expect(response).to have_http_status(:not_found)
      expect(rule.reload.slice(:pattern, :category_id)).to eq("pattern" => "SUPERMERCADO", "category_id" => groceries.id)
    end
  end

  describe "editing" do
    let(:rule) { create(:category_rule, user: user, category: groceries, pattern: "SUPERMERCADO") }

    it "shows the form with the current pattern and category" do
      get edit_category_rule_path(rule)

      expect(response).to have_http_status(:ok)
      assert_select "[data-component=field] input[name=?][value=?]", "category_rule[pattern]", "SUPERMERCADO"
      assert_select "select[name=?] option[selected][value=?]", "category_rule[category_id]", groceries.id.to_s
    end

    it "responds 422 with the field error when the new pattern is blank" do
      patch category_rule_path(rule), params: { category_rule: { pattern: "", category_id: groceries.id } }

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "#pattern_error", text: "Padrão não pode ficar em branco"
      expect(rule.reload.pattern).to eq("SUPERMERCADO")
    end

    it "lists top-level categories and their subcategories grouped, with the subcategory prefixed" do
      fruits = create(:category, user: user, name: "Frutas", parent: groceries)

      get edit_category_rule_path(rule)

      options = css_select("select[name='category_rule[category_id]'] option").map(&:text)
      expect(options).to eq([ "", "Mercado", "— Frutas" ])
    end

    it "saves the chosen subcategory itself, never its parent, on update" do
      fruits = create(:category, user: user, name: "Frutas", parent: groceries)

      patch category_rule_path(rule), params: { category_rule: { pattern: "SUPERMERCADO", category_id: fruits.id } }

      expect(rule.reload.category_id).to eq(fruits.id)
    end
  end

  describe "DELETE /category_rules/:id" do
    it "deletes the rule, keeps its transactions categorized and redirects" do
      rule = create(:category_rule, user: user, category: groceries, pattern: "SUPERMERCADO")
      categorized = transaction("SUPERMERCADO EXEMPLO", category: groceries, category_source: "rule")

      expect { delete category_rule_path(rule) }.to change(CategoryRule, :count).by(-1)

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(category_rules_path)
      expect(categorized.reload.slice(:category_id, :category_source)).to eq("category_id" => groceries.id, "category_source" => "rule")
    end
  end

  describe "another user's rule" do
    let(:foreign) { create(:category_rule, pattern: "ALHEIA") }

    it "responds 404 on edit" do
      get edit_category_rule_path(foreign)

      expect(response).to have_http_status(:not_found)
    end

    it "responds 404 on update and changes nothing" do
      patch category_rule_path(foreign), params: { category_rule: { pattern: "INVADIDA", category_id: groceries.id } }

      expect(response).to have_http_status(:not_found)
      expect(foreign.reload.pattern).to eq("ALHEIA")
    end

    it "responds 404 on destroy and keeps the rule" do
      foreign

      expect { delete category_rule_path(foreign) }.not_to change(CategoryRule, :count)

      expect(response).to have_http_status(:not_found)
    end
  end

  it "links to the rules from the categories page" do
    get categories_path

    assert_select "a[href=?]", category_rules_path, text: "Regras"
  end
end
