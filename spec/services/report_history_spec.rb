require "rails_helper"

RSpec.describe ReportHistory do
  let(:user) { create(:user) }
  let(:account) { create(:account, user: user) }
  let(:import) { create(:import, account: account) }
  let(:groceries) { create(:category, user: user, name: "Mercado") }
  let(:transport) { create(:category, user: user, name: "Transporte") }
  let(:transfer) { create(:category, user: user, name: "Transferência", kind: "transfer") }

  def month(number) = Date.new(2026, number, 1)

  def history(from: "2026-01", to: "2026-12", category_ids: nil)
    described_class.new(user, ReportFilter.new(user, from: from, to: to, category_ids: category_ids))
  end

  def transaction(amount_cents, reference_month:, category: nil)
    create(:transaction, import: import, account: account, amount_cents: amount_cents, reference_month: reference_month,
      category: category, category_source: ("rule" if category))
  end

  describe "#months" do
    it "lists every month of the filter period, including months without data" do
      transaction(-100, reference_month: month(8))

      expect(history(from: "2026-07", to: "2026-09").months).to eq([ month(7), month(8), month(9) ])
    end
  end

  describe "#rows" do
    it "lists expense categories with spending in the window by name, then uncategorized" do
      transaction(-100, category: transport, reference_month: month(8))
      transaction(-100, reference_month: month(9))
      transaction(-100, category: groceries, reference_month: month(9))
      transaction(-100, category: transfer, reference_month: month(9))
      create(:category, user: user, name: "Lazer")

      expect(history.rows).to eq([ groceries, transport, nil ])
    end

    it "has no uncategorized row when every transaction has a category" do
      transaction(-100, category: groceries, reference_month: month(9))

      expect(history.rows).to eq([ groceries ])
    end

    it "leaves out a category that only has spending outside the window" do
      transaction(-100, category: transport, reference_month: Date.new(2025, 1, 1))
      (1..12).each { |number| transaction(-100, category: groceries, reference_month: month(number)) }

      expect(history.rows).to eq([ groceries ])
    end

    it "leaves out a row whose net spending is zero in every month, keeping one that nets zero only across months" do
      transaction(-100, category: groceries, reference_month: month(8))
      transaction(100, category: groceries, reference_month: month(8))
      transaction(-100, category: transport, reference_month: month(8))
      transaction(100, category: transport, reference_month: month(9))

      report = history(from: "2026-08", to: "2026-09")

      expect(report.rows).to eq([ transport ])
      expect(report.months).to eq([ month(8), month(9) ])
      expect(report.cell_cents(transport, month(9))).to eq(-100)
      expect(report.row_total_cents(transport)).to eq(0)
    end

    it "counts only outflows for uncategorized, so an uncategorized inflow neither nets nor makes a row" do
      transaction(-500, reference_month: month(8))
      transaction(200, reference_month: month(8))
      transaction(300, reference_month: month(9))

      report = history(from: "2026-08", to: "2026-09")

      expect(report.rows).to eq([ nil ])
      expect(report.cell_cents(nil, month(8))).to eq(500)
      expect(report.cell_cents(nil, month(9))).to be_nil
      expect(report.period_total_cents).to eq(500)
    end

    it "drops a category that changes from expense to transfer" do
      transaction(-100, category: groceries, reference_month: month(9))
      transaction(-100, category: transport, reference_month: month(9))

      groceries.update!(kind: "transfer")

      expect(history.rows).to eq([ transport ])
    end

    it "lists a subcategory with spending in the window as its own row, right after its parent" do
      fruits = create(:category, user: user, name: "Frutas", parent: groceries)
      transaction(-100, category: transport, reference_month: month(7))
      transaction(-100, category: groceries, reference_month: month(8))
      transaction(-100, category: fruits, reference_month: month(9))

      expect(history.rows).to eq([ groceries, fruits, transport ])
    end

    it "includes a stub parent row with no direct spending anywhere in the window but a spending subcategory" do
      fruits = create(:category, user: user, name: "Frutas", parent: groceries)
      transaction(-100, category: fruits, reference_month: month(9))

      report = history

      expect(report.rows).to eq([ groceries, fruits ])
      expect(report.months.map { |m| report.cell_cents(groceries, m) }).to all(be_nil)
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

      report = history(from: "2026-07", to: "2026-09")

      expect(report.cell_cents(groceries, month(7))).to eq(7000)
      expect(report.cell_cents(transport, month(8))).to eq(-3000)
      expect(report.cell_cents(nil, month(8))).to eq(2500)
      expect(report.cell_cents(transport, month(9))).to eq(4000)
      expect(report.cell_cents(groceries, month(8))).to be_nil
      expect(report.months.map { |m| report.total_cents(m) }).to eq([ 7000, -500, 4000 ])
      expect(report.months.map { |m| report.total_cents(m) })
        .to eq(report.months.map { |m| MonthlyReport.new(user, m).total_cents })
    end

    it "matches MonthlyReport's total for a month whose only spending is a stub parent's subcategory" do
      fruits = create(:category, user: user, name: "Frutas", parent: groceries)
      transaction(-100, category: fruits, reference_month: month(8))

      report = history

      expect(report.total_cents(month(8))).to eq(100)
      expect(report.total_cents(month(8))).to eq(MonthlyReport.new(user, month(8)).total_cents)
    end

    it "leaves out other users' transactions" do
      create(:transaction, amount_cents: -500, reference_month: month(9))
      transaction(-100, category: groceries, reference_month: month(9))
      create(:transaction, amount_cents: -500, reference_month: month(10))

      report = history(from: "2026-09", to: "2026-10")

      expect(report.months).to eq([ month(9), month(10) ])
      expect(report.rows).to eq([ groceries ])
      expect(report.total_cents(month(9))).to eq(100)
      expect(report.total_cents(month(10))).to eq(0)
    end
  end

  describe "category filter" do
    let(:fruits) { create(:category, user: user, name: "Frutas", parent: groceries) }

    before do
      transaction(-1000, category: groceries, reference_month: month(8))
      transaction(-200, category: fruits, reference_month: month(8))
      transaction(-300, category: transport, reference_month: month(8))
      transaction(-50, reference_month: month(8))
      transaction(-9000, category: transfer, reference_month: month(8))
    end

    it "sums a chosen parent with its subcategories only" do
      report = history(category_ids: [ groceries.id.to_s ])

      expect(report.rows).to eq([ groceries, fruits ])
      expect(report.total_cents(month(8))).to eq(1200)
    end

    it "shows the parent of a subcategory chosen alone as a stub without its direct spending" do
      report = history(category_ids: [ fruits.id.to_s ])

      expect(report.rows).to eq([ groceries, fruits ])
      expect(report.cell_cents(groceries, month(8))).to be_nil
      expect(report.row_total_cents(groceries)).to be_nil
      expect(report.total_cents(month(8))).to eq(200)
    end

    it "leaves uncategorized out of rows and totals when categories are chosen without none" do
      report = history(category_ids: [ transport.id.to_s ])

      expect(report.rows).to eq([ transport ])
      expect(report.period_total_cents).to eq(300)
    end

    it "includes uncategorized when none is chosen" do
      report = history(category_ids: [ transport.id.to_s, "none" ])

      expect(report.rows).to eq([ transport, nil ])
      expect(report.period_total_cents).to eq(350)
    end

    it "shows only uncategorized when none is the only choice" do
      expect(history(category_ids: [ "none" ]).rows).to eq([ nil ])
    end

    it "never sums a transfer category, even when its id is passed" do
      report = history(category_ids: [ transfer.id.to_s ])

      expect(report.period_total_cents).to eq(1550)
    end
  end

  describe "#row_total_cents and #period_total_cents" do
    it "sums each row across the period and the whole period, keeping negatives" do
      transaction(-1000, category: groceries, reference_month: month(7))
      transaction(-500, category: groceries, reference_month: month(9))
      transaction(3000, category: transport, reference_month: month(8))
      transaction(-250, reference_month: month(9))

      report = history(from: "2026-07", to: "2026-09")

      expect(report.row_total_cents(groceries)).to eq(1500)
      expect(report.row_total_cents(transport)).to eq(-3000)
      expect(report.row_total_cents(nil)).to eq(250)
      expect(report.period_total_cents).to eq(-1250)
      expect(report.period_total_cents).to eq(report.months.sum { |m| report.total_cents(m) })
    end
  end

  describe "#empty?" do
    it "is true when the period only has a transfer" do
      transaction(-300000, category: transfer, reference_month: month(9))
      transaction(-100, category: groceries, reference_month: month(5))

      expect(history(from: "2026-08", to: "2026-10").empty?).to be(true)
    end

    it "is false when the period has spending" do
      transaction(-100, category: groceries, reference_month: month(9))

      expect(history(from: "2026-08", to: "2026-10").empty?).to be(false)
    end
  end
end
