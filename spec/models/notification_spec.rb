require "rails_helper"

RSpec.describe Notification do
  let(:user) { create(:user) }
  let(:import) { create(:import, user:, account: create(:account, user:)) }

  it "keeps a single notification per import" do
    create(:notification, import:)

    expect {
      described_class.transaction(requires_new: true) { described_class.insert!({ user_id: user.id, import_id: import.id }) }
    }.to raise_error(ActiveRecord::RecordNotUnique)
    expect(described_class.where(import:).count).to eq(1)
  end

  it "is deleted with its import" do
    notification = create(:notification, import:)
    other = create(:notification)

    import.destroy!

    expect(described_class.exists?(notification.id)).to be(false)
    expect(described_class.exists?(other.id)).to be(true)
  end

  it "is deleted with its user" do
    notification = create(:notification, import:)
    other = create(:notification)

    user.destroy!

    expect(described_class.exists?(notification.id)).to be(false)
    expect(described_class.exists?(other.id)).to be(true)
  end

  describe ".unread" do
    it "returns only notifications without read_at" do
      unread = create(:notification, import:)
      create(:notification, read_at: Time.current)

      expect(described_class.unread).to contain_exactly(unread)
    end
  end

  describe ".recent" do
    it "returns the 10 newest, newest first" do
      notifications = Array.new(11) { |n| create(:notification, created_at: n.hours.ago) }

      expect(described_class.recent).to eq(notifications.first(10))
    end

    it "breaks a created_at tie by the highest id" do
      created_at = Time.current.change(usec: 0)
      first = create(:notification, created_at:)
      second = create(:notification, created_at:)

      expect(described_class.recent).to eq([ second, first ])
    end
  end

  describe "#read" do
    it "records when it was read" do
      notification = create(:notification, import:)

      travel_to Time.zone.local(2026, 11, 15, 10, 30) do
        notification.read
      end

      expect(notification.reload.read_at).to eq(Time.zone.local(2026, 11, 15, 10, 30))
      expect(notification).to be_read
    end

    it "keeps the first read_at when read again" do
      notification = create(:notification, import:, read_at: Time.zone.local(2026, 11, 1, 8, 0))

      notification.read

      expect(notification.reload.read_at).to eq(Time.zone.local(2026, 11, 1, 8, 0))
    end
  end

  describe "#title" do
    it "says the import of the account finished" do
      account = create(:account, user:, name: "Nubank")
      notification = create(:notification, import: create(:import, account:, status: :completed))

      expect(notification.title).to eq("Importação de Nubank concluída")
    end

    it "says the import failed" do
      account = create(:account, user:, name: "Nubank")
      notification = create(:notification, import: create(:import, account:, status: :failed))

      expect(notification.title).to eq("Importação de Nubank falhou")
    end

    it "uses the new account name of an AI import that failed without an account", :ai_model do
      import = create(:import, :with_new_account, user:, new_account_name: "Banco Novo", status: :failed)

      expect(create(:notification, import:).title).to eq("Importação de Banco Novo falhou")
    end
  end
end
