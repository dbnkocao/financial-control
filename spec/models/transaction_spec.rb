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
end
