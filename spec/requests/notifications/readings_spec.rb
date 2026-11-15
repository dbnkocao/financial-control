require "rails_helper"

RSpec.describe "Notification readings", type: :request do
  let(:user) { create(:user) }
  let(:import) { create(:import, user:, account: create(:account, user:), status: :completed) }

  describe "POST /notifications/:notification_id/reading" do
    it "marks the user's notification as read and redirects to its import with 303" do
      sign_in_as user
      other = create(:notification)
      notification = create(:notification, import:)

      travel_to Time.zone.local(2026, 11, 15, 10, 30) do
        post notification_reading_path(notification)
      end

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(import_path(import))
      expect(notification.reload.read_at).to eq(Time.zone.local(2026, 11, 15, 10, 30))
      expect(other.reload.read_at).to be_nil
    end

    it "keeps the first read_at of a notification already read and still redirects with 303" do
      sign_in_as user
      notification = create(:notification, import:, read_at: Time.zone.local(2026, 11, 1, 8, 0))

      post notification_reading_path(notification)

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(import_path(import))
      expect(notification.reload.read_at).to eq(Time.zone.local(2026, 11, 1, 8, 0))
    end

    it "responds 404 for another user's notification and leaves it unread" do
      sign_in_as user
      notification = create(:notification)

      post notification_reading_path(notification)

      expect(response).to have_http_status(:not_found)
      expect(notification.reload.read_at).to be_nil
    end

    it "redirects a visitor to sign in and leaves the notification unread" do
      notification = create(:notification, import:)

      post notification_reading_path(notification)

      expect(response).to redirect_to(new_session_path)
      expect(notification.reload.read_at).to be_nil
    end
  end
end
