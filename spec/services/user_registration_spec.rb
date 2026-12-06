require "rails_helper"

RSpec.describe UserRegistration do
  include ActiveJob::TestHelper

  let(:user) { build(:user, email_address: "fulano@example.com") }

  it "saves nothing when creating the defaults fails midway" do
    failing_defaults = Class.new do
      def create_for(user)
        user.categories.create!(name: "Mercado", kind: "expense")
        raise "falha ao criar os padrões"
      end
    end.new

    expect {
      expect { described_class.new(user, defaults: failing_defaults).save }.to raise_error(RuntimeError)
    }.to not_change(User, :count).and not_change(Category, :count).and not_change(CategoryRule, :count)
  end

  it "returns false and saves nothing when the user is invalid" do
    user.email_address = "sem-arroba"

    result = nil
    expect { result = described_class.new(user).save }
      .to not_change(User, :count).and not_change(Category, :count).and not_change(CategoryRule, :count)

    expect(result).to be(false)
    expect(user.errors[:email_address]).to be_present
    expect(enqueued_jobs).to be_empty
  end

  it "enqueues the confirmation email and leaves the user unconfirmed" do
    expect { described_class.new(user).save }.to have_enqueued_mail(EmailConfirmationsMailer, :confirm).with(user)

    expect(user.reload).not_to be_confirmed
  end

  it "saves the user with the default categories, rules and import formats" do
    expect(described_class.new(user).save).to be(true)

    expect(user.reload.categories.count).to eq(13)
    expect(user.category_rules.count).to eq(4)
    expect(user.import_formats.pluck(:name)).to contain_exactly("Conta Nubank", "Cartão Nubank", "Cartão XP")
  end
end
