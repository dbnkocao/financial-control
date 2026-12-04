require "rails_helper"

RSpec.describe Transaction, type: :model do
  describe "dependent destruction" do
    it "deleting an import deletes its transactions and keeps another import's" do
      import = create(:import)
      other_import = create(:import, account: import.account)
      transaction = create(:transaction, import: import, account: import.account)
      other_transaction = create(:transaction, import: other_import, account: other_import.account)

      import.destroy!

      expect(Transaction.exists?(transaction.id)).to be(false)
      expect(Transaction.exists?(other_transaction.id)).to be(true)
    end

    it "deleting an account deletes its imports and transactions and keeps another account's" do
      account = create(:account)
      other_account = create(:account)
      import = create(:import, account: account)
      other_import = create(:import, account: other_account)
      transaction = create(:transaction, import: import, account: account)
      other_transaction = create(:transaction, import: other_import, account: other_account)

      account.destroy!

      expect(Import.exists?(import.id)).to be(false)
      expect(Transaction.exists?(transaction.id)).to be(false)
      expect(Import.exists?(other_import.id)).to be(true)
      expect(Transaction.exists?(other_transaction.id)).to be(true)
    end
  end

  describe "external_id uniqueness" do
    it "raises RecordNotUnique for a repeated external_id in the same account" do
      account = create(:account)
      import = create(:import, account: account)
      create(:transaction, account: account, import: import, external_id: "abc123")

      expect {
        create(:transaction, account: account, import: import, external_id: "abc123")
      }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "allows the same external_id when the account is different" do
      account = create(:account)
      import = create(:import, account: account)
      create(:transaction, account: account, import: import, external_id: "abc123")

      other_account = create(:account)
      other_import = create(:import, account: other_account)

      expect {
        create(:transaction, account: other_account, import: other_import, external_id: "abc123")
      }.to change(Transaction, :count).by(1)
    end

    it "allows two transactions with a nil external_id in the same account" do
      account = create(:account)
      import = create(:import, account: account)
      create(:transaction, account: account, import: import, external_id: nil)

      expect {
        create(:transaction, account: account, import: import, external_id: nil)
      }.to change(Transaction, :count).by(1)
    end
  end

  describe "filters" do
    let(:category) { create(:category) }

    it "uncategorized returns only transactions without a category" do
      without = create(:transaction)
      create(:transaction, category: category, category_source: "manual")

      expect(Transaction.uncategorized).to contain_exactly(without)
    end

    it "recent_first orders by occurred_on descending" do
      older = create(:transaction, occurred_on: Date.new(2026, 8, 1))
      newer = create(:transaction, occurred_on: Date.new(2026, 8, 20))
      middle = create(:transaction, occurred_on: Date.new(2026, 8, 10))

      expect(Transaction.recent_first).to eq([ newer, middle, older ])
    end

    it "in_reference_month returns only that reference month" do
      august = create(:transaction, reference_month: Date.new(2026, 8, 1))
      create(:transaction, reference_month: Date.new(2026, 9, 1))

      expect(Transaction.in_reference_month(Date.new(2026, 8, 1))).to contain_exactly(august)
    end

    it "in_category returns only that category's transactions" do
      mine = create(:transaction, category: category, category_source: "rule")
      create(:transaction, category: create(:category), category_source: "rule")
      create(:transaction)

      expect(Transaction.in_category(category.id)).to contain_exactly(mine)
    end
  end

  describe ".spending" do
    it "includes expense and uncategorized transactions" do
      expense = create(:transaction, category: create(:category, kind: "expense"), category_source: "rule")
      uncategorized = create(:transaction)

      expect(Transaction.spending).to contain_exactly(expense, uncategorized)
    end

    it "excludes uncategorized inflows but keeps a refund in an expense category" do
      outflow = create(:transaction, amount_cents: -1000)
      create(:transaction, amount_cents: 1000)
      refund = create(:transaction, amount_cents: 500, category: create(:category, kind: "expense"), category_source: "rule")

      expect(Transaction.spending).to contain_exactly(outflow, refund)
    end

    it "excludes transfer transactions" do
      create(:transaction, category: create(:category, kind: "transfer"), category_source: "rule")
      expense = create(:transaction, category: create(:category, kind: "expense"), category_source: "rule")

      expect(Transaction.spending).to contain_exactly(expense)
    end

    it "excludes income transactions" do
      create(:transaction, category: create(:category, kind: "income"), category_source: "rule")
      expense = create(:transaction, category: create(:category, kind: "expense"), category_source: "rule")

      expect(Transaction.spending).to contain_exactly(expense)
    end

    it "drops a category's transactions once it changes from expense to transfer" do
      category = create(:category, kind: "expense")
      create(:transaction, category: category, category_source: "rule")
      uncategorized = create(:transaction)

      category.update!(kind: "transfer")

      expect(Transaction.spending).to contain_exactly(uncategorized)
    end
  end

  describe ".month_from_param" do
    it "reads aaaa-mm as the first day of the month" do
      expect(Transaction.month_from_param("2026-08")).to eq(Date.new(2026, 8, 1))
    end

    it "returns nil for anything else" do
      expect([ "2026-13", "2026-8", "agosto", "", nil ].map { |value| Transaction.month_from_param(value) }).to all(be_nil)
    end
  end

  describe ".description_matching" do
    def descriptions(term) = Transaction.description_matching(term).map(&:description)

    it "matches a part of the description ignoring case" do
      create(:transaction, description: "UBER TRIP")
      create(:transaction, description: "Padaria")

      expect(descriptions("uber")).to eq([ "UBER TRIP" ])
    end

    it "ignores accents in both directions" do
      create(:transaction, description: "CAFÉ DA ESQUINA")
      create(:transaction, description: "CAFE CENTRAL")

      expect(descriptions("cafe")).to contain_exactly("CAFÉ DA ESQUINA", "CAFE CENTRAL")
      expect(descriptions("café")).to contain_exactly("CAFÉ DA ESQUINA", "CAFE CENTRAL")
    end

    it "ignores case of accented letters" do
      create(:transaction, description: "CONTA DE ÁGUA")

      expect(descriptions("água")).to eq([ "CONTA DE ÁGUA" ])
    end

    it "treats % and _ as literal characters" do
      create(:transaction, description: "500 REAIS")
      create(:transaction, description: "DESCONTO 50% LOJA")
      create(:transaction, description: "abc")
      create(:transaction, description: "a_c")

      expect(descriptions("50%")).to eq([ "DESCONTO 50% LOJA" ])
      expect(descriptions("a_c")).to eq([ "a_c" ])
    end

    it "strips spaces around the term" do
      create(:transaction, description: "UBER TRIP")

      expect(descriptions("  uber ")).to eq([ "UBER TRIP" ])
    end

    it "does not filter for a blank term" do
      create(:transaction, description: "UBER TRIP")
      create(:transaction, description: "Padaria")

      expect([ nil, "", "   " ].map { |term| descriptions(term).size }).to eq([ 2, 2, 2 ])
    end
  end

  describe ".in_accounts and .in_categories" do
    it "in_accounts returns only transactions of the given accounts and nothing for an empty list" do
      account = create(:account)
      mine = create(:transaction, account: account, import: create(:import, account: account))
      create(:transaction)

      expect(Transaction.in_accounts([ account.id ])).to contain_exactly(mine)
      expect(Transaction.in_accounts([])).to be_empty
    end

    it "in_categories returns only transactions of the given categories and nothing for an empty list" do
      parent = create(:category)
      child = create(:category, parent: parent)
      in_parent = create(:transaction, category: parent, category_source: "rule")
      in_child = create(:transaction, category: child, category_source: "rule")
      create(:transaction, category: create(:category), category_source: "rule")

      expect(Transaction.in_categories(parent.self_and_subcategory_ids)).to contain_exactly(in_parent, in_child)
      expect(Transaction.in_categories([])).to be_empty
    end
  end

  describe ".occurred_from and .occurred_until" do
    let!(:first_day) { create(:transaction, occurred_on: Date.new(2026, 9, 1)) }
    let!(:middle) { create(:transaction, occurred_on: Date.new(2026, 9, 10)) }
    let!(:last_day) { create(:transaction, occurred_on: Date.new(2026, 9, 20)) }

    it "occurred_from includes the given day" do
      expect(Transaction.occurred_from(Date.new(2026, 9, 10))).to contain_exactly(middle, last_day)
    end

    it "occurred_until includes the given day" do
      expect(Transaction.occurred_until(Date.new(2026, 9, 10))).to contain_exactly(first_day, middle)
    end

    it "returns only that day when from and to are the same day" do
      day = Date.new(2026, 9, 10)

      expect(Transaction.occurred_from(day).occurred_until(day)).to contain_exactly(middle)
    end

    it "returns nothing when from is after to" do
      expect(Transaction.occurred_from(Date.new(2026, 9, 20)).occurred_until(Date.new(2026, 9, 1))).to be_empty
    end
  end

  describe ".date_from_param" do
    it "reads aaaa-mm-dd as a date" do
      expect(Transaction.date_from_param("2026-09-10")).to eq(Date.new(2026, 9, 10))
    end

    it "returns nil for anything else" do
      values = [ "2026-02-30", "2026-9-10", "10/09/2026", "abc", "", nil ]

      expect(values.map { |value| Transaction.date_from_param(value) }).to all(be_nil)
    end
  end

  describe ".filtered" do
    def filtered(**options) = Transaction.filtered(uncategorized: false, month: nil, **options)

    it "does not filter by account, category, description or date when they are nil" do
      first = create(:transaction)
      second = create(:transaction)

      expect(filtered).to contain_exactly(first, second)
    end

    it "combines every filter with uncategorized and month" do
      account = create(:account)
      import = create(:import, account: account)
      category = create(:category)
      match = create(:transaction, account: account, import: import, description: "Uber Trip", occurred_on: Date.new(2026, 9, 10), reference_month: Date.new(2026, 9, 1))
      create(:transaction, account: account, import: import, description: "Uber Trip", occurred_on: Date.new(2026, 9, 10), reference_month: Date.new(2026, 9, 1), category: category, category_source: "rule")
      create(:transaction, account: account, import: import, description: "Uber Trip", occurred_on: Date.new(2026, 9, 10), reference_month: Date.new(2026, 10, 1))
      create(:transaction, account: account, import: import, description: "Padaria", occurred_on: Date.new(2026, 9, 10), reference_month: Date.new(2026, 9, 1))
      create(:transaction, description: "Uber Trip", occurred_on: Date.new(2026, 9, 10), reference_month: Date.new(2026, 9, 1))
      create(:transaction, account: account, import: import, description: "Uber Trip", occurred_on: Date.new(2026, 8, 31), reference_month: Date.new(2026, 9, 1))

      result = Transaction.filtered(uncategorized: true, month: Date.new(2026, 9, 1), account_ids: [ account.id ], category_ids: nil,
        description: "uber", from: Date.new(2026, 9, 1), to: Date.new(2026, 9, 30))

      expect(result).to contain_exactly(match)
    end

    it "orders by occurred_on descending and breaks ties by id descending" do
      older = create(:transaction, occurred_on: Date.new(2026, 9, 1))
      same_day_first = create(:transaction, occurred_on: Date.new(2026, 9, 10))
      same_day_second = create(:transaction, occurred_on: Date.new(2026, 9, 10))

      expect(filtered).to eq([ same_day_second, same_day_first, older ])
    end
  end

  describe "#categorize_manually" do
    let(:category) { create(:category) }

    it "sets the category with manual source on an uncategorized transaction" do
      transaction = create(:transaction)

      transaction.categorize_manually(category)

      expect(transaction.reload.slice(:category_id, :category_source)).to eq("category_id" => category.id, "category_source" => "manual")
    end

    it "overwrites a rule categorization with manual" do
      transaction = create(:transaction, category: create(:category), category_source: "rule")

      transaction.categorize_manually(category)

      expect(transaction.reload.slice(:category_id, :category_source)).to eq("category_id" => category.id, "category_source" => "manual")
    end
  end
end
