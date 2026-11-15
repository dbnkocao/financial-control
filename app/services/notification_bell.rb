class NotificationBell
  def initialize(user)
    @user = user
  end

  def locals
    { notifications: user.notifications.recent.includes(import: :account).to_a, unread_count: user.notifications.unread.count }
  end

  # Updates the badge and the list in place, so the bell keeps its open/closed state.
  def broadcast
    bell = locals

    Turbo::StreamsChannel.broadcast_update_to(stream, target: "notification_count", partial: "notifications/count",
                                                      locals: { unread_count: bell[:unread_count] })
    Turbo::StreamsChannel.broadcast_update_to(stream, target: "notification_list", partial: "notifications/list",
                                                      locals: { notifications: bell[:notifications] })
  end

  private
    attr_reader :user

    def stream = [ user, :notifications ]
end
