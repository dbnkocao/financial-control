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

  describe "kind" do
    it "must be one of the supported sources" do
      account = build(:account, kind: "itau")

      expect(account).not_to be_valid
      expect(account.errors[:kind]).to be_present
    end

    it "cannot change after creation" do
      account = create(:account, kind: "nubank_checking")

      expect { account.update(kind: "xp_card") }.to raise_error(ActiveRecord::ReadonlyAttributeError)
      expect(account.reload.kind).to eq("nubank_checking")
    end

    it "has a Portuguese label for each source" do
      labels = %w[nubank_checking nubank_card xp_card].map { |kind| build(:account, kind: kind).kind_label }

      expect(labels).to eq([ "Conta Nubank", "Cartão Nubank", "Cartão XP" ])
    end
  end
end
