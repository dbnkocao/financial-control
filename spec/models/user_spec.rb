require "rails_helper"

RSpec.describe User, type: :model do
  describe "email_address" do
    it "is stored stripped and downcased and collides with an existing address" do
      create(:user, email_address: "fulano@x.com")
      user = build(:user, email_address: " Fulano@X.com ")

      expect(user.email_address).to eq("fulano@x.com")
      expect(user).not_to be_valid
      expect(user.errors.full_messages_for(:email_address)).to include("E-mail já cadastrado")
    end

    it "is invalid when blank" do
      expect(build(:user, email_address: "")).to have_error_on(:email_address)
    end

    it "is invalid without an email format" do
      expect(build(:user, email_address: "sem-arroba")).to have_error_on(:email_address)
    end
  end

  describe "password" do
    it "is invalid when the confirmation differs" do
      user = build(:user, password: "senha-segura", password_confirmation: "outra-senha")

      expect(user).to have_error_on(:password_confirmation)
    end

    it "is invalid on create without a confirmation" do
      user = build(:user, password: "senha-segura", password_confirmation: nil)

      expect(user).to have_error_on(:password_confirmation)
    end

    it "requires at least 8 characters" do
      expect(build(:user, password: "a" * 7)).to have_error_on(:password)
      expect(build(:user, password: "a" * 8)).to be_valid
    end

    it "accepts at most 72 bytes" do
      expect(build(:user, password: "a" * 72)).to be_valid
      expect(build(:user, password: "a" * 73)).to have_error_on(:password)
    end

    it "counts the limit in bytes, not characters" do
      expect(build(:user, password: "á" * 36)).to be_valid
      expect(build(:user, password: "á" * 36 + "a")).to have_error_on(:password)
    end
  end

  matcher :have_error_on do |attribute|
    match do |record|
      record.invalid? && record.errors[attribute].present?
    end
  end

  describe "imports", :ai_model do
    it "includes imports with and without account, and none of another user" do
      user = create(:user)
      with_account = create(:import, account: create(:account, user:))
      without_account = create(:import, :with_new_account, user:)
      create(:import, :with_new_account)
      create(:import)

      expect(user.imports).to contain_exactly(with_account, without_account)
    end

    it "destroys the user's imports with the user, including imports without account" do
      user = create(:user)
      create(:import, account: create(:account, user:))
      create(:import, :with_new_account, user:)
      kept = create(:import, :with_new_account)

      user.destroy!

      expect(Import.all).to contain_exactly(kept)
    end
  end
end
