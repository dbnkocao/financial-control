require "rails_helper"

RSpec.describe Categories::ApplyToMatching do
  let(:user) { create(:user) }
  let(:account) { create(:account, user: user) }
  let(:import) { create(:import, account: account) }
  let(:category) { create(:category, user: user, name: "Transporte") }

  def transaction(description, **attributes)
    create(:transaction, import: import, account: account, description: description, **attributes)
  end

  def apply(pattern)
    described_class.new(user, pattern: pattern, category: category).call
  end

  it "categorizes the uncategorized transactions whose description contains the pattern, ignoring case, as rule" do
    upper = transaction("UBER TRIP")
    lower = transaction("pagamento uber eats")
    unrelated = transaction("PADARIA")

    apply("Uber")

    expect(upper.reload).to have_attributes(category_id: category.id, category_source: "rule")
    expect(lower.reload).to have_attributes(category_id: category.id, category_source: "rule")
    expect(unrelated.reload).to have_attributes(category_id: nil, category_source: nil)
  end

  it "ignores case of accented letters, like CategoryMatcher" do
    accented = transaction("PADARIA PÃO QUENTE")
    unaccented = transaction("PADARIA PAO QUENTE")

    apply("pão")

    expect(accented.reload.category_id).to eq(category.id)
    expect(unaccented.reload.category_id).to be_nil
  end

  it "does not touch transactions that already have a category" do
    other = create(:category, user: user, name: "Lazer")
    manual = transaction("UBER TRIP", category: other, category_source: "manual")

    apply("uber")

    expect(manual.reload).to have_attributes(category_id: other.id, category_source: "manual")
  end

  it "does not touch another user's transactions" do
    other_account = create(:account)
    other_import = create(:import, account: other_account)
    foreign = create(:transaction, import: other_import, account: other_account, description: "UBER TRIP")

    apply("uber")

    expect(foreign.reload.category_id).to be_nil
  end

  it "treats % and _ in the pattern as literal characters" do
    literal = transaction("DESCONTO 50% LOJA")
    wildcard = transaction("DESCONTO 500 REAIS")
    underscore = transaction("PAGTO AB")

    apply("50%")
    apply("A_")

    expect(literal.reload.category_id).to eq(category.id)
    expect(wildcard.reload.category_id).to be_nil
    expect(underscore.reload.category_id).to be_nil
  end
end
