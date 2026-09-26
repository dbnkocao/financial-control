require "rails_helper"

RSpec.describe CategoryMatcher do
  let(:user) { create(:user) }
  let(:transfer) { create(:category, user:, name: "Transferência", kind: "transfer") }
  let(:food) { create(:category, user:, name: "Alimentação fora") }
  let(:transport) { create(:category, user:, name: "Transporte") }

  def rule(pattern, category)
    create(:category_rule, user:, category:, pattern:)
  end

  def category_id_for(description)
    described_class.for(user).category_id_for(description)
  end

  it "matches a pattern regardless of case" do
    rule("Pagamento de fatura", transfer)

    expect(category_id_for("PAGAMENTO DE FATURA")).to eq(transfer.id)
  end

  it "requires the trailing space of a pattern to be in the description" do
    rule("Pagamento em ", transfer)

    expect(category_id_for("Pagamento em 05/09")).to eq(transfer.id)
    expect(category_id_for("Pagamento emitido")).to be_nil
    expect(category_id_for("Pagamento em")).to be_nil
  end

  it "prefers the longest matching pattern" do
    rule("Uber", transport)
    rule("Uber Eats", food)

    expect(category_id_for("UBER EATS PEDIDO")).to eq(food.id)
    expect(category_id_for("UBER TRIP")).to eq(transport.id)
  end

  it "breaks a tie in pattern length with the rule created first" do
    rule("MERCADO", food)
    rule("EXEMPLO", transport)

    expect(category_id_for("MERCADO EXEMPLO")).to eq(food.id)
  end

  it "returns nil when no rule matches" do
    rule("Pagamento de fatura", transfer)

    expect(category_id_for("PADARIA MODELO")).to be_nil
  end

  it "ignores the rules of other users" do
    create(:category_rule, pattern: "PADARIA")
    rule("Uber", transport)
    create(:category_rule, pattern: "MODELO")

    expect(category_id_for("PADARIA MODELO")).to be_nil
  end
end
