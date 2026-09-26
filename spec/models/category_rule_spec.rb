require "rails_helper"

RSpec.describe CategoryRule, type: :model do
  it "is deleted with its category, leaving other categories' rules alone" do
    user = create(:user)
    transfer = create(:category, user: user, name: "Transferência", kind: "transfer")
    groceries = create(:category, user: user, name: "Mercado")
    create(:category_rule, category: transfer, pattern: "Pagamento de fatura")
    kept = create(:category_rule, category: groceries, pattern: "SUPERMERCADO")

    expect { transfer.destroy }.to change(CategoryRule, :count).by(-1)

    expect(CategoryRule.all).to contain_exactly(kept)
  end

  it "keeps the pattern exactly as typed, including trailing spaces" do
    rule = create(:category_rule, pattern: "Pagamento em ")

    expect(rule.reload.pattern).to eq("Pagamento em ")
  end
end
