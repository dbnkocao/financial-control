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
