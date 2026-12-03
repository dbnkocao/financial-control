require "rails_helper"

RSpec.describe MonthlyReport do
  let(:month) { Date.new(2026, 8, 1) }
  let(:user) { create(:user) }
  let(:account) { create(:account, user: user) }
  let(:import) { create(:import, account: account) }
  let(:groceries) { create(:category, user: user, name: "Mercado") }
  let(:transport) { create(:category, user: user, name: "Transporte") }
  let(:transfer) { create(:category, user: user, name: "Transferência", kind: "transfer") }
  let(:income) { create(:category, user: user, name: "Receita", kind: "income") }

  def transaction(amount_cents, category: nil, reference_month: month, on: import)
    create(:transaction, import: on, account: on.account, amount_cents: amount_cents, reference_month: reference_month,
      category: category, category_source: ("rule" if category))
  end

  def summary(report) = report.rows.map { |row| [ row.category&.name, row.spent_cents ] }

  describe "#rows" do
    it "has one row per expense category with transactions in the month, spent as the negated sum" do
      transaction(-10000, category: groceries)
      transaction(-2550, category: groceries)
      transaction(-4000, category: transport)
      create(:category, user: user, name: "Lazer")

      expect(summary(described_class.new(user, month))).to eq([ [ "Mercado", 12550 ], [ "Transporte", 4000 ] ])
    end

    it "nets a refund against a purchase in the same category" do
      transaction(-10000, category: groceries)
      transaction(3000, category: groceries)

      expect(summary(described_class.new(user, month))).to eq([ [ "Mercado", 7000 ] ])
    end

    it "shows a category whose only transaction is a refund as negative spending" do
      transaction(-10000, category: transport)
      transaction(3000, category: groceries)

      report = described_class.new(user, month)

      expect(summary(report)).to eq([ [ "Transporte", 10000 ], [ "Mercado", -3000 ] ])
      expect(report.total_cents).to eq(7000)
    end

    it "adds an uncategorized row last, counting only outflows, even when it is the biggest" do
      transaction(-50000)
      transaction(1000)
      transaction(-4000, category: groceries)

      report = described_class.new(user, month)

      expect(summary(report)).to eq([ [ "Mercado", 4000 ], [ nil, 50000 ] ])
      expect(report.total_cents).to eq(54000)
    end

    it "has no uncategorized row when the month's only uncategorized transaction is an inflow" do
      transaction(150000)
      transaction(-4000, category: groceries)

      report = described_class.new(user, month)

      expect(summary(report)).to eq([ [ "Mercado", 4000 ] ])
      expect(report.uncategorized_count).to eq(1)
    end

    it "leaves out a category when its net spending is zero" do
      transaction(-4000, category: groceries)
      transaction(4000, category: groceries)
      transaction(-1000, category: transport)

      report = described_class.new(user, month)

      expect(summary(report)).to eq([ [ "Transporte", 1000 ] ])
      expect(report.total_cents).to eq(1000)
    end

    it "orders by spending descending and breaks ties by name" do
      zoo = create(:category, user: user, name: "Zoológico")
      transaction(-1000, category: zoo)
      transaction(-1000, category: groceries)
      transaction(-9000, category: transport)

      expect(summary(described_class.new(user, month))).to eq([ [ "Transporte", 9000 ], [ "Mercado", 1000 ], [ "Zoológico", 1000 ] ])
    end

    it "leaves out other months and other users' transactions" do
      create(:transaction, amount_cents: -700, reference_month: month)
      transaction(-4000, category: groceries)
      transaction(-9000, category: groceries, reference_month: Date.new(2026, 9, 1))
      transaction(-8000, reference_month: Date.new(2026, 7, 1))
      create(:transaction, amount_cents: -900, reference_month: month)

      expect(summary(described_class.new(user, month))).to eq([ [ "Mercado", 4000 ] ])
    end
  end

  describe "#total_cents" do
    it "sums the rows and leaves transfer and income out" do
      transaction(-4000, category: groceries)
      transaction(-1500)
      transaction(-300000, category: transfer)
      transaction(500000, category: income)

      report = described_class.new(user, month)

      expect(report.total_cents).to eq(5500)
      expect(report.total_cents).to eq(report.rows.sum(&:spent_cents))
    end
  end

  describe "#uncategorized_count" do
    it "counts the month's uncategorized transactions" do
      transaction(-1500)
      transaction(200)
      transaction(-4000, category: groceries)
      transaction(-900, reference_month: Date.new(2026, 9, 1))

      expect(described_class.new(user, month).uncategorized_count).to eq(2)
    end
  end

  describe "#empty?" do
    it "is true when the user has no transaction in the month" do
      transaction(-4000, category: groceries, reference_month: Date.new(2026, 9, 1))
      create(:transaction, reference_month: month)

      expect(described_class.new(user, month).empty?).to be(true)
    end

    it "is false when the month only has a transfer" do
      transaction(-300000, category: transfer)

      report = described_class.new(user, month)

      expect(report.empty?).to be(false)
      expect(report.rows).to be_empty
    end
  end

  describe "category kind change" do
    it "drops a category that changes from expense to transfer on the next read" do
      transaction(-4000, category: groceries)
      transaction(-1000, category: transport)

      groceries.update!(kind: "transfer")

      expect(summary(described_class.new(user, month))).to eq([ [ "Transporte", 1000 ] ])
    end
  end

  describe "subcategories" do
    let(:fruits) { create(:category, user: user, name: "Frutas", parent: groceries) }

    it "shows a subcategory as its own row, separate from the parent's direct spending" do
      transaction(-4000, category: groceries)
      transaction(-1500, category: fruits)

      expect(summary(described_class.new(user, month))).to eq([ [ "Mercado", 4000 ], [ "Frutas", 1500 ] ])
    end

    it "adds a stub row for the parent (spent_cents nil) when it has no direct spending but a subcategory does" do
      transaction(-1500, category: fruits)

      report = described_class.new(user, month)

      expect(summary(report)).to eq([ [ "Mercado", nil ], [ "Frutas", 1500 ] ])
      expect(report.rows.first.spent_cents).to be_nil
    end

    it "shows neither the parent nor the subcategory when both have zero net spending in the month" do
      transaction(-4000, category: groceries)
      transaction(4000, category: groceries)
      transaction(-1500, category: fruits)
      transaction(1500, category: fruits)

      expect(summary(described_class.new(user, month))).to eq([])
    end

    it "sums the stub as zero and the subcategory once, without double-counting the parent" do
      transaction(-1500, category: fruits)
      transaction(-4000, category: transport)

      report = described_class.new(user, month)

      expect(report.total_cents).to eq(5500)
    end

    it "keeps the parent row immediately before its own subcategories, siblings ordered by spending descending" do
      restaurants = create(:category, user: user, name: "Restaurantes", parent: groceries)
      transaction(-9000, category: transport)
      transaction(-1000, category: groceries)
      transaction(-5000, category: restaurants)
      transaction(-2000, category: fruits)

      expect(summary(described_class.new(user, month))).to eq([
        [ "Transporte", 9000 ],
        [ "Mercado", 1000 ],
        [ "Restaurantes", 5000 ],
        [ "Frutas", 2000 ]
      ])
    end
  end

  describe ".initial_month_for" do
    let(:today) { Date.new(2026, 9, 26) }

    it "is the current month when it has a transaction" do
      transaction(-1000, reference_month: Date.new(2026, 9, 1))
      transaction(-1000, reference_month: Date.new(2026, 10, 1))

      expect(described_class.initial_month_for(user, today: today)).to eq(Date.new(2026, 9, 1))
    end

    it "is the most recent month with a transaction when the current month has none, ignoring other users" do
      create(:transaction, reference_month: Date.new(2026, 7, 1))
      transaction(-1000, reference_month: Date.new(2026, 6, 1))
      transaction(-1000, reference_month: Date.new(2026, 5, 1))
      create(:transaction, reference_month: Date.new(2026, 8, 1))

      expect(described_class.initial_month_for(user, today: today)).to eq(Date.new(2026, 6, 1))
    end

    it "is the current month when the user has no transaction" do
      create(:transaction, reference_month: Date.new(2026, 7, 1))

      expect(described_class.initial_month_for(user, today: today)).to eq(Date.new(2026, 9, 1))
    end
  end
end
