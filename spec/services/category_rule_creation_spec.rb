require "rails_helper"

RSpec.describe CategoryRuleCreation do
  let(:user) { create(:user) }
  let(:account) { create(:account, user: user) }
  let(:import) { create(:import, account: account) }
  let(:groceries) { create(:category, user: user, name: "Mercado") }
  let(:transfer) { create(:category, user: user, name: "Transferência", kind: "transfer") }

  def transaction(description, **attributes)
    create(:transaction, import: import, account: account, description: description, **attributes)
  end

  it "saves the rule and categorizes the user's uncategorized matching transactions by rule" do
    first = transaction("SUPERMERCADO EXEMPLO 03/08")
    second = transaction("supermercado exemplo 10/08")
    other = transaction("PADARIA MODELO")

    creation = described_class.new(user, pattern: "Supermercado Exemplo", category: groceries)

    expect(creation.save).to be(true)
    expect(creation.rule).to be_persisted
    expect(creation.rule.slice(:user_id, :category_id, :pattern))
      .to eq("user_id" => user.id, "category_id" => groceries.id, "pattern" => "Supermercado Exemplo")
    expect([ first, second ].map { |t| t.reload.slice(:category_id, :category_source) })
      .to all(eq("category_id" => groceries.id, "category_source" => "rule"))
    expect(other.reload.category_id).to be_nil
    expect(creation.categorized_count).to eq(2)
  end

  it "never changes a transaction that already has a category" do
    by_rule = transaction("SUPERMERCADO EXEMPLO", category: transfer, category_source: "rule")
    by_hand = transaction("SUPERMERCADO EXEMPLO", category: transfer, category_source: "manual")

    creation = described_class.new(user, pattern: "SUPERMERCADO", category: groceries)
    creation.save

    expect([ by_rule, by_hand ].map { |t| t.reload.slice(:category_id, :category_source) })
      .to eq([ { "category_id" => transfer.id, "category_source" => "rule" },
               { "category_id" => transfer.id, "category_source" => "manual" } ])
    expect(creation.categorized_count).to eq(0)
  end

  it "categorizes Pix transfers by the recipient's name" do
    pix = transaction("Transferência enviada pelo Pix - FULANO DE TAL - •••.000.000-•• - BANCO EXEMPLO")

    described_class.new(user, pattern: "FULANO DE TAL", category: transfer).save

    expect(pix.reload.slice(:category_id, :category_source)).to eq("category_id" => transfer.id, "category_source" => "rule")
  end

  it "applies the longest matching pattern among all the user's rules" do
    friends = create(:category, user: user, name: "Amigos")
    create(:category_rule, user: user, category: friends, pattern: "Pix - FULANO DE TAL")
    pix = transaction("Transferência enviada pelo Pix - FULANO DE TAL - BANCO EXEMPLO")

    creation = described_class.new(user, pattern: "FULANO", category: transfer)
    creation.save

    expect(pix.reload.slice(:category_id, :category_source)).to eq("category_id" => friends.id, "category_source" => "rule")
    expect(creation.categorized_count).to eq(1)
  end

  it "leaves another user's transactions alone" do
    other_user = create(:user)
    other_account = create(:account, user: other_user)
    foreign = create(:transaction, import: create(:import, account: other_account), account: other_account,
                                   description: "SUPERMERCADO EXEMPLO")

    described_class.new(user, pattern: "SUPERMERCADO", category: groceries).save

    expect(foreign.reload.category_id).to be_nil
  end

  it "returns false and changes nothing when the rule is invalid" do
    create(:category_rule, user: user, category: groceries, pattern: "SUPERMERCADO")
    pending = transaction("SUPERMERCADO EXEMPLO")

    creation = described_class.new(user, pattern: "supermercado", category: transfer)

    expect { expect(creation.save).to be(false) }.not_to change(CategoryRule, :count)
    expect(creation.rule.errors.full_messages_for(:pattern)).to eq([ "Padrão já está em uso" ])
    expect(pending.reload.category_id).to be_nil
    expect(creation.categorized_count).to eq(0)
  end

  it "matches the pattern with its surrounding spaces" do
    spaced = transaction("Pix - FULANO - BANCO EXEMPLO")
    glued = transaction("LOJA FULANOTECH")

    creation = described_class.new(user, pattern: " FULANO ", category: transfer)
    creation.save

    expect(spaced.reload.category_id).to eq(transfer.id)
    expect(glued.reload.category_id).to be_nil
    expect(creation.categorized_count).to eq(1)
  end

  it "rolls back the rule and every categorization when applying it fails" do
    first = transaction("SUPERMERCADO EXEMPLO 03/08")
    second = transaction("SUPERMERCADO EXEMPLO 10/08")
    matcher = instance_double(CategoryMatcher)
    allow(CategoryMatcher).to receive(:for).and_return(matcher)
    allow(matcher).to receive(:category_id_for).and_return(groceries.id)
    allow(matcher).to receive(:category_id_for).with(second.description).and_raise(ActiveRecord::StatementInvalid)

    creation = described_class.new(user, pattern: "SUPERMERCADO", category: groceries)

    expect { creation.save }.to raise_error(ActiveRecord::StatementInvalid)
    expect(CategoryRule.where(user: user)).to be_empty
    expect([ first, second ].map { |t| t.reload.category_id }).to eq([ nil, nil ])
  end
end
