require "rails_helper"

RSpec.describe ReportFilter do
  let(:today) { Date.new(2026, 10, 4) }
  let(:user) { create(:user) }
  let(:account) { create(:account, user: user) }
  let(:import) { create(:import, account: account) }
  let(:groceries) { create(:category, user: user, name: "Mercado") }
  let(:produce) { create(:category, user: user, name: "Hortifruti", parent: groceries) }
  let(:transport) { create(:category, user: user, name: "Transporte") }

  def month(year, number) = Date.new(year, number, 1)

  def filter(**params) = described_class.new(user, today: today, **params)

  describe "period" do
    it "defaults to the 12 consecutive months ending in the initial month of the user" do
      create(:transaction, import: import, account: account, reference_month: month(2026, 10))

      result = filter

      expect([ result.from, result.to ]).to eq([ month(2025, 11), month(2026, 10) ])
      expect(result.months).to eq((0..11).map { |offset| month(2025, 11) >> offset })
    end

    it "ends the default period in the most recent month with data when the current month has none" do
      create(:transaction, import: import, account: account, reference_month: month(2026, 7))

      expect([ filter.from, filter.to ]).to eq([ month(2025, 8), month(2026, 7) ])
    end

    it "uses every month from from to to, inclusive" do
      result = filter(from: "2026-07", to: "2026-09")

      expect(result.months).to eq([ month(2026, 7), month(2026, 8), month(2026, 9) ])
    end

    it "uses the default of a malformed bound" do
      expect([ filter(from: "2026-13", to: "lixo").from, filter(from: "2026-13", to: "lixo").to ])
        .to eq([ month(2025, 11), month(2026, 10) ])
    end

    it "uses the default for the missing bound when only from is given" do
      expect([ filter(from: "2026-03").from, filter(from: "2026-03").to ]).to eq([ month(2026, 3), month(2026, 10) ])
    end

    it "uses the default for the missing bound when only to is given" do
      expect([ filter(to: "2026-12").from, filter(to: "2026-12").to ]).to eq([ month(2025, 11), month(2026, 12) ])
    end

    it "swaps from and to when from is after to" do
      expect([ filter(from: "2026-09", to: "2026-07").from, filter(from: "2026-09", to: "2026-07").to ])
        .to eq([ month(2026, 7), month(2026, 9) ])
    end

    it "keeps the 24 months ending in to when the range is longer" do
      result = filter(from: "2023-01", to: "2026-09")

      expect([ result.from, result.to ]).to eq([ month(2024, 10), month(2026, 9) ])
      expect(result.months.size).to eq(24)
    end

    it "keeps a range of exactly 24 months" do
      expect(filter(from: "2024-10", to: "2026-09").from).to eq(month(2024, 10))
    end
  end

  describe "categories" do
    it "does not filter when no category is given" do
      result = filter

      expect(result.filtering_categories?).to be(false)
      expect(result.category_ids).to be_nil
      expect(result.include_uncategorized?).to be(true)
    end

    it "expands a parent to itself and its subcategories" do
      produce

      result = filter(category_ids: [ groceries.id.to_s ])

      expect(result.selected_category_ids).to eq([ groceries.id ])
      expect(result.category_ids).to contain_exactly(groceries.id, produce.id)
    end

    it "keeps a subcategory alone without its parent" do
      expect(filter(category_ids: [ produce.id.to_s ]).category_ids).to eq([ produce.id ])
    end

    it "excludes uncategorized when categories are chosen without none" do
      expect(filter(category_ids: [ transport.id.to_s ]).include_uncategorized?).to be(false)
    end

    it "includes uncategorized when none is chosen" do
      result = filter(category_ids: [ "none" ])

      expect(result.uncategorized_selected?).to be(true)
      expect(result.include_uncategorized?).to be(true)
      expect(result.category_ids).to eq([])
    end

    it "ignores ids of other users, created before and after the session user" do
      before_user = create(:category, user: create(:user, email_address: "antes@example.com"))
      user
      after_user = create(:category, user: create(:user, email_address: "depois@example.com"))

      result = filter(category_ids: [ before_user.id.to_s, after_user.id.to_s, transport.id.to_s ])

      expect(result.selected_category_ids).to eq([ transport.id ])
    end

    it "ignores transfer and income categories" do
      transfer = create(:category, user: user, name: "Transferência", kind: "transfer")
      income = create(:category, user: user, name: "Receita", kind: "income")

      expect(filter(category_ids: [ transfer.id.to_s, income.id.to_s ]).filtering_categories?).to be(false)
    end

    it "behaves as no filter when no value is valid" do
      result = filter(category_ids: [ "999999", "abc", "" ])

      expect(result.filtering_categories?).to be(false)
      expect(result.category_ids).to be_nil
      expect(result.include_uncategorized?).to be(true)
    end

    it "ignores a non-list value" do
      expect(filter(category_ids: { "a" => "1" }).filtering_categories?).to be(false)
    end
  end

  describe "view" do
    it "is table by default" do
      expect(filter.view).to eq("table")
      expect(filter.chart?).to be(false)
    end

    it "is chart when asked" do
      expect(filter(view: "chart").chart?).to be(true)
    end

    it "is table for an unknown value" do
      expect(filter(view: "pizza").view).to eq("table")
    end
  end

  describe "#to_params" do
    it "carries the effective period, the valid categories and the view" do
      result = filter(from: "2026-09", to: "2026-07", category_ids: [ transport.id.to_s, "999999", "none" ], view: "chart")

      expect(result.to_params).to eq(
        from: "2026-07", to: "2026-09", category_ids: [ transport.id.to_s, "none" ], view: "chart"
      )
    end

    it "switches only the view" do
      expect(filter(from: "2026-07", to: "2026-09").to_params(view: "chart"))
        .to eq(from: "2026-07", to: "2026-09", view: "chart")
    end
  end
end
