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

  def create_rule(pattern:, category:, format: :turbo_stream)
    post category_rules_path, params: { category_rule: { pattern: pattern, category_id: category.id } }, as: format
  end

  describe "POST /category_rules" do
    it "saves the rule for the signed-in user" do
      owner = create(:user)
      create(:user)
      owner_category = create(:category, user: owner, name: "Mercado")
      sign_in_as owner

      expect { create_rule(pattern: "SUPERMERCADO", category: owner_category, format: :html) }.to change(CategoryRule, :count).by(1)

      rule = CategoryRule.last
      expect(rule.slice(:user_id, :category_id, :pattern))
        .to eq("user_id" => owner.id, "category_id" => owner_category.id, "pattern" => "SUPERMERCADO")
      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(transactions_path(uncategorized: 1))
      expect(flash[:notice]).to eq("Regra criada, 0 transações categorizadas")
    end

    it "answers with the count and removes the categorized rows from the queue" do
      first = transaction("SUPERMERCADO EXEMPLO 03/08")
      second = transaction("SUPERMERCADO EXEMPLO 10/08")
      untouched = transaction("PADARIA MODELO")

      create_rule(pattern: "supermercado exemplo", category: groceries)

      body = Nokogiri::HTML.fragment(response.body)
      expect(body.at_css("turbo-stream[action='update'][target='rule_offer'] template").text)
        .to include("Regra criada, 2 transações categorizadas")
      removed = body.css("turbo-stream[action='remove']").map { |stream| stream["target"] }
      expect(removed).to contain_exactly("transaction_#{first.id}", "transaction_#{second.id}")
      expect(untouched.reload.category_id).to be_nil
    end

    it "responds 422 with the field error when the pattern already exists" do
      create(:category_rule, user: user, category: groceries, pattern: "SUPERMERCADO")

      expect { create_rule(pattern: "supermercado", category: groceries) }.not_to change(CategoryRule, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(Nokogiri::HTML.fragment(response.body).at_css("#pattern_error").text.strip).to eq("Padrão já está em uso")
    end

    it "responds 422 with the field error when the pattern is blank" do
      expect { create_rule(pattern: "", category: groceries, format: :html) }.not_to change(CategoryRule, :count)

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "#pattern_error", text: "Padrão não pode ficar em branco"
    end

    it "responds 404 for another user's category and saves nothing" do
      expect { create_rule(pattern: "SUPERMERCADO", category: create(:category)) }.not_to change(CategoryRule, :count)

      expect(response).to have_http_status(:not_found)
    end
  end
end
