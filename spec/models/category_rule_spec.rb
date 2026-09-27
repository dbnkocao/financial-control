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

  describe "pattern" do
    let(:user) { create(:user) }
    let(:category) { create(:category, user: user) }

    it "is unique per user without regard to case" do
      create(:category_rule, category: category, pattern: "UBER")
      rule = build(:category_rule, category: category, pattern: "uber")

      expect(rule).not_to be_valid
      expect(rule.errors.full_messages_for(:pattern)).to eq([ "Padrão já está em uso" ])
    end

    it "can repeat another user's pattern" do
      create(:category_rule, pattern: "UBER")

      expect(build(:category_rule, category: category, pattern: "UBER")).to be_valid
    end

    it "is required" do
      rule = build(:category_rule, category: category, pattern: "")

      expect(rule).not_to be_valid
      expect(rule.errors.full_messages_for(:pattern)).to eq([ "Padrão não pode ficar em branco" ])
    end

    it "keeps surrounding spaces, so it does not collide with the trimmed pattern" do
      create(:category_rule, category: category, pattern: "FULANO")
      rule = create(:category_rule, category: category, pattern: " FULANO ")

      expect(rule.reload.pattern).to eq(" FULANO ")
    end
  end
end
