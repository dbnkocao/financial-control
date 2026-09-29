require "rails_helper"

RSpec.describe Account, type: :model do
  let(:user) { create(:user) }

  describe "name" do
    it "is unique per user without regard to case" do
      create(:account, user: user, name: "Nubank")
      account = build(:account, user: user, name: "nubank")

      expect(account).not_to be_valid
      expect(account.errors[:name]).to be_present
    end

    it "can repeat another user's account name" do
      create(:account, name: "Nubank")

      expect(build(:account, user: user, name: "Nubank")).to be_valid
    end

    it "is required" do
      account = build(:account, name: "")

      expect(account).not_to be_valid
      expect(account.errors[:name]).to be_present
    end

    it "is stored without surrounding spaces and compared without them" do
      create(:account, user: user, name: " Nubank ")
      account = build(:account, user: user, name: "nubank ")

      expect(user.accounts.first.name).to eq("Nubank")
      expect(account).not_to be_valid
    end
  end

  describe "import_format" do
    it "is required" do
      account = build(:account, import_format: nil)

      expect(account).not_to be_valid
      expect(account.errors[:import_format_id]).to be_present
    end

    it "cannot change after creation" do
      original = create(:import_format, :csv, user: user)
      other = create(:import_format, :pdf, user: user)
      account = create(:account, user: user, import_format: original)

      expect { account.update(import_format: other) }.to raise_error(ActiveRecord::ReadonlyAttributeError)
      expect(account.reload.import_format).to eq(original)
    end
  end
end
