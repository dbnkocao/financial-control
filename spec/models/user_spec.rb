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
      expect(build(:user, password: "a" * 6 + "!")).to have_error_on(:password)
      expect(build(:user, password: "a" * 7 + "!")).to be_valid
    end

    it "accepts at most 72 bytes" do
      expect(build(:user, password: "a" * 71 + "!")).to be_valid
      expect(build(:user, password: "a" * 72 + "!")).to have_error_on(:password)
    end

    it "counts the limit in bytes, not characters" do
      expect(build(:user, password: "á" * 35 + "!!")).to be_valid
      expect(build(:user, password: "á" * 35 + "!!!")).to have_error_on(:password)
    end

    it "requires at least one letter" do
      user = build(:user, password: "1234567!")

      expect(user).not_to be_valid
      expect(user.errors.full_messages_for(:password)).to include("Senha precisa ter pelo menos uma letra")
    end

    it "accepts accented letters as letters" do
      expect(build(:user, password: "ção-1234")).to be_valid
    end

    it "requires at least one special character" do
      user = build(:user, password: "senhasegura1")

      expect(user).not_to be_valid
      expect(user.errors.full_messages_for(:password)).to include("Senha precisa ter pelo menos um caractere especial (ex.: ! @ # -)")
    end

    it "rejects a common password regardless of case" do
      %w[p@ssw0rd P@SSW0RD senha@123].each do |password|
        user = build(:user, password:)

        expect(user).not_to be_valid
        expect(user.errors.full_messages_for(:password)).to include("Senha é muito comum, escolha outra")
      end
    end

    it "rejects a password containing the email local part" do
      user = build(:user, email_address: "fulano@x.com", password: "Fulano-2026")

      expect(user).not_to be_valid
      expect(user.errors.full_messages_for(:password)).to include("Senha não pode conter seu e-mail")
    end

    it "ignores an email local part shorter than 3 characters" do
      expect(build(:user, email_address: "ab@x.com", password: "abacaxi-doce")).to be_valid
    end

    it "does not validate the strength when the password is not being changed" do
      user = create(:user)
      user.update_column(:password_digest, BCrypt::Password.create("12345678"))

      expect(User.find(user.id).update(email_address: "novo@example.com")).to be(true)
    end
  end

  matcher :have_error_on do |attribute|
    match do |record|
      record.invalid? && record.errors[attribute].present?
    end
  end

  describe "#email_address_matches?" do
    let(:user) { build(:user, email_address: "fulano@example.com") }

    it "matches the address ignoring surrounding spaces and case" do
      expect(user.email_address_matches?(" Fulano@Example.com ")).to be(true)
    end

    it "does not match another address" do
      expect(user.email_address_matches?("ciclano@example.com")).to be(false)
    end

    it "does not match a blank value" do
      expect(user.email_address_matches?(nil)).to be(false)
      expect(user.email_address_matches?("")).to be(false)
    end
  end

  describe "email confirmation" do
    it "is confirmed only after confirm, which is idempotent" do
      user = create(:user, :unconfirmed)
      expect(user).not_to be_confirmed

      confirmation = user.confirm
      expect(user).to be_confirmed
      expect(user.confirm).to eq(confirmation)
      expect(EmailConfirmation.where(user:).count).to eq(1)
    end

    it "finds the user by a token until it expires" do
      user = create(:user, :unconfirmed)
      token = user.generate_token_for(:email_confirmation)

      expect(User.find_by_token_for(:email_confirmation, token)).to eq(user)

      travel User::EMAIL_CONFIRMATION_EXPIRES_IN + 1.minute
      expect(User.find_by_token_for(:email_confirmation, token)).to be_nil
    end

    it "invalidates the token when the email changes" do
      user = create(:user, :unconfirmed)
      token = user.generate_token_for(:email_confirmation)

      user.update!(email_address: "outro@example.com")

      expect(User.find_by_token_for(:email_confirmation, token)).to be_nil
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
