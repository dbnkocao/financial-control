require "rails_helper"

RSpec.describe "Notification bulk readings", type: :request do
  let(:user) { create(:user) }
  let(:account) { create(:account, user:, name: "Nubank") }

  def notify(read_at: nil)
    create(:notification, import: create(:import, user:, account:, status: :completed), read_at:)
  end

  describe "POST /notifications/bulk_reading" do
    it "marks only the listed notifications as read and updates the bell in place" do
      sign_in_as user
      listed = notify
      unlisted = notify

      travel_to Time.zone.local(2026, 11, 15, 10, 30) do
        post notifications_bulk_reading_path, params: { notification_ids: [ listed.id ] }, as: :turbo_stream
      end

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq(Mime[:turbo_stream])
      expect(response.body).to include('target="notification_count"', 'target="notification_list"')
      expect(response.body[/data-notification-count="(\d+)"/, 1]).to eq("1")
      expect(listed.reload.read_at).to eq(Time.zone.local(2026, 11, 15, 10, 30))
      expect(unlisted.reload.read_at).to be_nil
    end

    it "keeps the first read_at of a notification already read" do
      sign_in_as user
      notification = notify(read_at: Time.zone.local(2026, 11, 1, 8, 0))

      post notifications_bulk_reading_path, params: { notification_ids: [ notification.id ] }, as: :turbo_stream

      expect(notification.reload.read_at).to eq(Time.zone.local(2026, 11, 1, 8, 0))
    end

    it "leaves another user's notification unread" do
      sign_in_as user
      other = create(:notification)

      post notifications_bulk_reading_path, params: { notification_ids: [ other.id ] }, as: :turbo_stream

      expect(response).to have_http_status(:ok)
      expect(other.reload.read_at).to be_nil
    end

    it "redirects back with 303 for an HTML request" do
      sign_in_as user
      notification = notify

      post notifications_bulk_reading_path, params: { notification_ids: [ notification.id ] }, headers: { "HTTP_REFERER" => accounts_url }

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(accounts_url)
      expect(notification.reload).to be_read
    end

    it "redirects a visitor to sign in and leaves the notifications unread" do
      notification = notify

      post notifications_bulk_reading_path, params: { notification_ids: [ notification.id ] }

      expect(response).to redirect_to(new_session_path)
      expect(notification.reload.read_at).to be_nil
    end
  end
end
