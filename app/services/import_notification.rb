class ImportNotification
  def initialize(import)
    @import = import
  end

  def call
    import.user.notifications.create_or_find_by!(import:)
    NotificationBell.new(import.user).broadcast
  end

  private
    attr_reader :import
end
