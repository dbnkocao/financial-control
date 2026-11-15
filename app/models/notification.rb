class Notification < ApplicationRecord
  RECENT_LIMIT = 10

  belongs_to :user
  belongs_to :import

  scope :unread, -> { where(read_at: nil) }
  scope :recent, -> { order(created_at: :desc, id: :desc).limit(RECENT_LIMIT) }

  def self.bell_locals(user)
    { notifications: user.notifications.recent.includes(import: :account), unread_count: user.notifications.unread.count }
  end

  def read
    update!(read_at: Time.current) unless read?
  end

  def title
    if import.completed?
      "Importação de #{import.account_name} concluída"
    else
      "Importação de #{import.account_name} falhou"
    end
  end

  def read? = read_at.present?
end
