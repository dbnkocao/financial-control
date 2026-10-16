require "rails_helper"

RSpec.describe ReportChart do
  let(:user) { create(:user) }
  let(:account) { create(:account, user: user) }
  let(:import) { create(:import, account: account) }
  let(:groceries) { create(:category, user: user, name: "Mercado") }
  let(:produce) { create(:category, user: user, name: "Hortifruti", parent: groceries) }
  let(:transport) { create(:category, user: user, name: "Transporte") }
  let(:leisure) { create(:category, user: user, name: "Lazer") }

  def month(number) = Date.new(2026, number, 1)

  def transaction(amount_cents, reference_month:, category: nil)
    create(:transaction, import: import, account: account, amount_cents: amount_cents, reference_month: reference_month,
      category: category, category_source: ("rule" if category))
  end

  def history(from: "2026-07", to: "2026-09", category_ids: nil)
    ReportHistory.new(user, ReportFilter.new(user, from: from, to: to, category_ids: category_ids))
  end

  def chart(**options) = described_class.new(history(**options))

  describe "#composition" do
    it "has one bar per top-level category with subcategories rolled into the parent, in decreasing order" do
      transaction(-1000, category: groceries, reference_month: month(7))
      transaction(-700, category: produce, reference_month: month(8))
      transaction(-2000, category: transport, reference_month: month(8))
      transaction(-150, reference_month: month(9))

      composition = chart.composition

      expect(composition[:labels]).to eq([ "Transporte", "Mercado", "Sem categoria" ])
      expect(composition[:values]).to eq([ 2000, 1700, 150 ])
    end

    it "keeps the name order on ties" do
      transaction(-500, category: transport, reference_month: month(7))
      transaction(-500, category: leisure, reference_month: month(7))

      expect(chart.composition[:labels]).to eq([ "Lazer", "Transporte" ])
    end

    it "sums to the period total of the history" do
      transaction(-1000, category: groceries, reference_month: month(7))
      transaction(-700, category: produce, reference_month: month(8))
      transaction(3000, category: transport, reference_month: month(9))
      transaction(-150, reference_month: month(9))

      report = history

      expect(described_class.new(report).composition[:values].sum).to eq(report.period_total_cents)
    end

    it "keeps a negative total" do
      transaction(3000, category: transport, reference_month: month(8))
      transaction(-100, category: groceries, reference_month: month(8))

      composition = chart.composition

      expect(composition[:labels]).to eq([ "Mercado", "Transporte" ])
      expect(composition[:values]).to eq([ 100, -3000 ])
    end

    it "breaks a parent down into its direct part and each subcategory with spending" do
      transaction(-1000, category: groceries, reference_month: month(7))
      transaction(-700, category: produce, reference_month: month(8))

      expect(chart.composition[:breakdowns]).to eq([
        [ { label: "Mercado", cents: 1000 }, { label: "Hortifruti", cents: 700 } ]
      ])
    end

    it "leaves out a zero direct part from the breakdown" do
      transaction(-700, category: produce, reference_month: month(8))

      expect(chart.composition[:breakdowns]).to eq([ [ { label: "Hortifruti", cents: 700 } ] ])
    end

    it "has no breakdown for a category without subcategory spending, nor for Sem categoria" do
      produce
      transaction(-1000, category: groceries, reference_month: month(7))
      transaction(-150, reference_month: month(9))

      expect(chart.composition[:breakdowns]).to eq([ [], [] ])
    end
  end

  describe "#evolution" do
    it "has one label per month and one dataset per top-level category in composition order, with zeros" do
      transaction(-1000, category: groceries, reference_month: month(7))
      transaction(-700, category: produce, reference_month: month(9))
      transaction(-2000, category: transport, reference_month: month(8))

      evolution = chart.evolution

      expect(evolution[:labels]).to eq([ "07/2026", "08/2026", "09/2026" ])
      expect(evolution[:datasets].map { |dataset| [ dataset[:label], dataset[:values] ] }).to eq([
        [ "Transporte", [ 0, 2000, 0 ] ],
        [ "Mercado", [ 1000, 0, 700 ] ]
      ])
    end

    it "breaks each month of a parent down by subcategory" do
      transaction(-1000, category: groceries, reference_month: month(7))
      transaction(-700, category: produce, reference_month: month(9))
      transaction(-300, category: groceries, reference_month: month(9))

      expect(chart.evolution[:datasets].first[:breakdowns]).to eq([
        [],
        [],
        [ { label: "Mercado", cents: 300 }, { label: "Hortifruti", cents: 700 } ]
      ])
    end

    it "only has the chosen categories" do
      transaction(-1000, category: groceries, reference_month: month(7))
      transaction(-2000, category: transport, reference_month: month(8))

      expect(chart(category_ids: [ groceries.id.to_s ]).evolution[:datasets].map { |dataset| dataset[:label] })
        .to eq([ "Mercado" ])
    end
  end

  describe "Demais categorias in #composition" do
    def categories(count) = (1..count).map { |n| create(:category, user: user, name: format("Categoria %02d", n)) }

    it "keeps the first 5 slices and folds the rest into Demais categorias when there are more than 6" do
      seven = categories(7)
      seven.each_with_index { |category, index| transaction(-(1000 - index * 10), category: category, reference_month: month(7)) }

      composition = chart.composition

      expect(composition[:labels]).to eq(seven.first(5).map(&:name) + [ "Demais categorias" ])
      expect(composition[:values].last).to eq(950 + 940)
      expect(composition[:breakdowns].last).to eq([ { label: "Categoria 06", cents: 950 }, { label: "Categoria 07", cents: 940 } ])
      expect(composition[:others]).to be(true)
    end

    it "keeps the period total when folding" do
      categories(9).each_with_index { |category, index| transaction(-(100 + index), category: category, reference_month: month(8)) }

      expect(chart.composition[:values].sum).to eq(history.period_total_cents)
    end

    it "does not fold exactly 6 slices" do
      categories(6).each { |category| transaction(-100, category: category, reference_month: month(7)) }

      composition = chart.composition

      expect(composition[:labels]).not_to include("Demais categorias")
      expect(composition[:others]).to be(false)
    end

    it "gives a category the same rank in both charts" do
      categories(9).each_with_index { |category, index| transaction(-(1000 - index * 10), category: category, reference_month: month(7)) }

      pie = chart.composition[:labels].first(5)
      lines = chart.evolution[:datasets].map { |dataset| dataset[:label] }.first(5)

      expect(pie).to eq(lines)
    end
  end

  describe "Demais categorias in #evolution" do
    def categories(count) = (1..count).map { |n| create(:category, user: user, name: format("Categoria %02d", n)) }

    it "keeps the first 7 groups and folds the rest into Demais categorias when there are more than 8" do
      nine = categories(9)
      nine.each_with_index { |category, index| transaction(-(1000 - index * 10), category: category, reference_month: month(7)) }
      transaction(-5, category: nine[8], reference_month: month(8))

      datasets = chart.evolution[:datasets]

      expect(datasets.map { |dataset| dataset[:label] }).to eq(nine.first(7).map(&:name) + [ "Demais categorias" ])
      expect(datasets.last[:others]).to be(true)
      expect(datasets.first(7).pluck(:others)).to all(be_nil)
      expect(datasets.last[:values]).to eq([ 930 + 920, 5, 0 ])
      expect(datasets.last[:breakdowns]).to eq([
        [ { label: "Categoria 08", cents: 930 }, { label: "Categoria 09", cents: 920 } ],
        [ { label: "Categoria 09", cents: 5 } ],
        []
      ])
    end

    it "keeps the period total when folding" do
      categories(10).each_with_index { |category, index| transaction(-(100 + index), category: category, reference_month: month(8)) }

      evolution_total = chart.evolution[:datasets].sum { |dataset| dataset[:values].sum }

      expect(evolution_total).to eq(history.period_total_cents)
    end

    it "does not fold exactly 8 groups" do
      categories(8).each { |category| transaction(-100, category: category, reference_month: month(7)) }

      expect(chart.evolution[:datasets].map { |dataset| dataset[:label] }).not_to include("Demais categorias")
      expect(chart.evolution[:datasets].size).to eq(8)
    end
  end
end
