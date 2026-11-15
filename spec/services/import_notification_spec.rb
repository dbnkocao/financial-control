require "rails_helper"
require "turbo/broadcastable/test_helper"

RSpec.describe ImportNotification do
  include Turbo::Broadcastable::TestHelper

  let(:user) { create(:user) }
  let(:import) { create(:import, user:, account: create(:account, user:), status: :completed) }

  it "creates an unread notification of the import owner" do
    create(:notification)

    described_class.new(import).call

    notification = Notification.find_by!(import:)
    expect(notification.user).to eq(user)
    expect(notification.read_at).to be_nil
  end

  it "keeps a single notification when called twice" do
    2.times { described_class.new(import).call }

    expect(Notification.where(import:).count).to eq(1)
  end

  it "updates the bell's count and list on the user's notifications stream" do
    create(:notification, import: create(:import, user:, account: import.account, status: :failed))
    create(:notification, import: create(:import, user:, account: import.account, status: :failed), read_at: Time.current)
    create(:notification)

    described_class.new(import).call

    broadcasts = capture_turbo_stream_broadcasts([ user, :notifications ])

    expect(broadcasts.map { |b| [ b["action"], b["target"] ] })
      .to eq([ [ "update", "notification_count" ], [ "update", "notification_list" ] ])
    expect(broadcasts.first.to_html[/data-notification-count="(\d+)"/, 1]).to eq("2")
    expect(broadcasts.last.to_html).to include("Importação de #{import.account.name} concluída")
  end

  it "does not broadcast on another user's stream" do
    other = create(:user)

    described_class.new(import).call

    expect(capture_turbo_stream_broadcasts([ other, :notifications ])).to be_empty
    expect(capture_turbo_stream_broadcasts([ user, :notifications ]).size).to eq(2)
  end
end
