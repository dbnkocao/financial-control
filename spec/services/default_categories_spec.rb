require "rails_helper"

RSpec.describe DefaultCategories do
  let(:user) { create(:user) }

  it "creates the 13 default categories with their kinds" do
    described_class.new.create_for(user)

    expect(user.categories.pluck(:name, :kind)).to contain_exactly(
      [ "Mercado", "expense" ],
      [ "Alimentação fora", "expense" ],
      [ "Transporte", "expense" ],
      [ "Moradia", "expense" ],
      [ "Saúde", "expense" ],
      [ "Assinaturas", "expense" ],
      [ "Compras", "expense" ],
      [ "Lazer", "expense" ],
      [ "Educação", "expense" ],
      [ "Pets", "expense" ],
      [ "Outros", "expense" ],
      [ "Transferência", "transfer" ],
      [ "Receita", "income" ]
    )
  end

  it "creates the 4 default rules, all pointing to the user's own Transferência" do
    described_class.new.create_for(user)

    transfer = user.categories.find_by!(name: "Transferência")
    expect(user.category_rules.pluck(:pattern)).to contain_exactly(
      "Pagamento de fatura",
      "Pagamento em ",
      "Pagamentos Validos Normais",
      "Pagamento de boleto efetuado - BANCO XP"
    )
    expect(user.category_rules.map(&:category)).to all(eq(transfer))
  end

  it "leaves another user's categories and rules untouched" do
    other = create(:user)
    described_class.new.create_for(other)
    before = [ other.categories.pluck(:id, :name), other.category_rules.pluck(:id, :pattern, :category_id) ]

    user
    create(:user)

    described_class.new.create_for(user)

    expect([ other.categories.pluck(:id, :name), other.category_rules.pluck(:id, :pattern, :category_id) ]).to eq(before)
    expect(user.categories.count).to eq(13)
  end
end
