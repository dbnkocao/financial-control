require "rails_helper"
require "turbo/broadcastable/test_helper"

RSpec.describe NotificationBell do
  include Turbo::Broadcastable::TestHelper

  let(:user) { create(:user) }
  let(:account) { create(:account, user:, name: "Nubank") }

  def notify(status: :completed, read_at: nil, created_at: Time.current)
    create(:notification, import: create(:import, user:, account:, status:), read_at:, created_at:)
  end

  describe "#locals" do
    it "returns the user's 5 newest notifications, already loaded, and the unread count" do
      notifications = Array.new(6) { |n| notify(created_at: n.hours.ago, read_at: (Time.current if n.even?)) }
      create(:notification)

      locals = described_class.new(user).locals

      expect(locals[:notifications]).to be_an(Array)
      expect(locals[:notifications]).to eq(notifications.first(5))
      expect(locals[:unread_count]).to eq(3)
    end
  end

  describe "#broadcast" do
    it "updates the count and the list on the user's stream only" do
      notify
      notify(status: :failed, read_at: Time.current)
      other = create(:user)

      described_class.new(user).broadcast

      broadcasts = capture_turbo_stream_broadcasts([ user, :notifications ])
      expect(broadcasts.map { |b| [ b["action"], b["target"] ] })
        .to eq([ [ "update", "notification_count" ], [ "update", "notification_list" ] ])
      expect(broadcasts.first.to_html[/data-notification-count="(\d+)"/, 1]).to eq("1")
      expect(broadcasts.last.to_html).to include("Importação de Nubank concluída", "Importação de Nubank falhou")
      expect(capture_turbo_stream_broadcasts([ other, :notifications ])).to be_empty
    end

    it "offers to mark the listed notifications as read only while one of them is unread" do
      unread = notify
      read = notify(status: :failed, read_at: Time.current)

      described_class.new(user).broadcast
      list = capture_turbo_stream_broadcasts([ user, :notifications ]).last.to_html

      expect(list).to include("Marcar todas como lidas")
      expect(list.scan(/name="notification_ids\[\]" value="(\d+)"/).flatten.map(&:to_i)).to contain_exactly(unread.id, read.id)

      unread.read
      described_class.new(user).broadcast

      expect(capture_turbo_stream_broadcasts([ user, :notifications ]).last.to_html).not_to include("Marcar todas como lidas")
    end

    it "sends no badge and the empty message when the user has no notification" do
      described_class.new(user).broadcast

      broadcasts = capture_turbo_stream_broadcasts([ user, :notifications ])
      expect(broadcasts.first.to_html).not_to include("data-notification-count")
      expect(broadcasts.last.to_html).to include("Nenhuma notificação")
    end

    it "titles a failed AI import by its new account name", :ai_model do
      create(:notification, import: create(:import, :with_new_account, user:, new_account_name: "Banco Novo", status: :failed))

      described_class.new(user).broadcast

      expect(capture_turbo_stream_broadcasts([ user, :notifications ]).last.to_html).to include("Importação de Banco Novo falhou")
    end
  end
end
