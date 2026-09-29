require "rails_helper"

RSpec.describe ReportHistory do
  let(:user) { create(:user) }
  let(:account) { create(:account, user: user) }
  let(:import) { create(:import, account: account) }
  let(:groceries) { create(:category, user: user, name: "Mercado") }
  let(:transport) { create(:category, user: user, name: "Transporte") }
  let(:transfer) { create(:category, user: user, name: "Transferência", kind: "transfer") }

  def month(number) = Date.new(2026, number, 1)

  def transaction(amount_cents, reference_month:, category: nil)
    create(:transaction, import: import, account: account, amount_cents: amount_cents, reference_month: reference_month,
      category: category, category_source: ("rule" if category))
  end

  describe "#months" do
    it "keeps the 12 most recent months with data in chronological order" do
      (1..12).each { |number| transaction(-100, reference_month: month(number)) }
      transaction(-100, reference_month: Date.new(2025, 12, 1))

      expect(described_class.new(user).months).to eq((1..12).map { |number| month(number) })
    end

    it "shows only the existing months when there are fewer than 12" do
      transaction(-100, reference_month: month(8))
      transaction(-100, reference_month: month(6))
      transaction(-100, reference_month: month(7))
      create(:transaction, reference_month: month(5))

      expect(described_class.new(user).months).to eq([ month(6), month(7), month(8) ])
    end

    it "counts a month that only has a transfer as a month with data" do
      transaction(-100, category: groceries, reference_month: month(8))
      transaction(-300000, category: transfer, reference_month: month(9))

      history = described_class.new(user)

      expect(history.months).to eq([ month(8), month(9) ])
      expect(history.total_cents(month(9))).to eq(0)
    end
  end

  describe "#rows" do
    it "lists expense categories with spending in the window by name, then uncategorized" do
      transaction(-100, category: transport, reference_month: month(8))
      transaction(-100, reference_month: month(9))
      transaction(-100, category: groceries, reference_month: month(9))
      transaction(-100, category: transfer, reference_month: month(9))
      create(:category, user: user, name: "Lazer")

      expect(described_class.new(user).rows).to eq([ groceries, transport, nil ])
    end

    it "has no uncategorized row when every transaction has a category" do
      transaction(-100, category: groceries, reference_month: month(9))

      expect(described_class.new(user).rows).to eq([ groceries ])
    end

    it "leaves out a category that only has spending outside the window" do
      transaction(-100, category: transport, reference_month: Date.new(2025, 1, 1))
      (1..12).each { |number| transaction(-100, category: groceries, reference_month: month(number)) }

      expect(described_class.new(user).rows).to eq([ groceries ])
    end

    it "leaves out a row whose net spending is zero in every month, keeping one that nets zero only across months" do
      transaction(-100, category: groceries, reference_month: month(8))
      transaction(100, category: groceries, reference_month: month(8))
      transaction(-500, reference_month: month(9))
      transaction(500, reference_month: month(9))
      transaction(-100, category: transport, reference_month: month(8))
      transaction(100, category: transport, reference_month: month(9))

      history = described_class.new(user)

      expect(history.rows).to eq([ transport ])
      expect(history.months).to eq([ month(8), month(9) ])
      expect(history.cell_cents(transport, month(9))).to eq(-100)
    end

    it "drops a category that changes from expense to transfer" do
      transaction(-100, category: groceries, reference_month: month(9))
      transaction(-100, category: transport, reference_month: month(9))

      groceries.update!(kind: "transfer")

      expect(described_class.new(user).rows).to eq([ transport ])
    end

    it "lists a subcategory with spending in the window as its own row, right after its parent" do
      fruits = create(:category, user: user, name: "Frutas", parent: groceries)
      transaction(-100, category: transport, reference_month: month(7))
      transaction(-100, category: groceries, reference_month: month(8))
      transaction(-100, category: fruits, reference_month: month(9))

      expect(described_class.new(user).rows).to eq([ groceries, fruits, transport ])
    end

    it "includes a stub parent row with no direct spending anywhere in the window but a spending subcategory" do
      fruits = create(:category, user: user, name: "Frutas", parent: groceries)
      transaction(-100, category: fruits, reference_month: month(9))

      history = described_class.new(user)

      expect(history.rows).to eq([ groceries, fruits ])
      expect(history.months.map { |m| history.cell_cents(groceries, m) }).to all(be_nil)
    end
  end

  describe "#cell_cents and #total_cents" do
    it "computes each cell like the monthly report and matches its total in every month" do
      create(:transaction, amount_cents: -777, reference_month: month(8))
      transaction(-10000, category: groceries, reference_month: month(7))
      transaction(3000, category: groceries, reference_month: month(7))
      transaction(3000, category: transport, reference_month: month(8))
      transaction(-2500, reference_month: month(8))
      transaction(-4000, category: transport, reference_month: month(9))
      transaction(-300000, category: transfer, reference_month: month(9))
      create(:transaction, amount_cents: -888, reference_month: month(9))

      history = described_class.new(user)

      expect(history.cell_cents(groceries, month(7))).to eq(7000)
      expect(history.cell_cents(transport, month(8))).to eq(-3000)
      expect(history.cell_cents(nil, month(8))).to eq(2500)
      expect(history.cell_cents(transport, month(9))).to eq(4000)
      expect(history.cell_cents(groceries, month(8))).to be_nil
      expect(history.months.map { |m| history.total_cents(m) }).to eq([ 7000, -500, 4000 ])
      expect(history.months.map { |m| history.total_cents(m) })
        .to eq(history.months.map { |m| MonthlyReport.new(user, m).total_cents })
    end

    it "matches MonthlyReport's total for a month whose only spending is a stub parent's subcategory" do
      fruits = create(:category, user: user, name: "Frutas", parent: groceries)
      transaction(-100, category: fruits, reference_month: month(8))

      history = described_class.new(user)

      expect(history.total_cents(month(8))).to eq(100)
      expect(history.total_cents(month(8))).to eq(MonthlyReport.new(user, month(8)).total_cents)
    end

    it "leaves out other users' transactions" do
      create(:transaction, amount_cents: -500, reference_month: month(9))
      transaction(-100, category: groceries, reference_month: month(9))
      create(:transaction, amount_cents: -500, reference_month: month(10))

      history = described_class.new(user)

      expect(history.months).to eq([ month(9) ])
      expect(history.rows).to eq([ groceries ])
      expect(history.total_cents(month(9))).to eq(100)
    end
  end
end
