class ImportNotification
  def initialize(import)
    @import = import
  end

  def call
    user.notifications.create_or_find_by!(import:)
    broadcast_bell
  end

  private
    attr_reader :import

    def user = import.user

    def broadcast_bell
      Turbo::StreamsChannel.broadcast_replace_to(
        [ user, :notifications ],
        target: "notification_bell",
        partial: "notifications/bell",
        locals: Notification.bell_locals(user)
      )
    end
end
