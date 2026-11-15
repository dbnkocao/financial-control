class Notification < ApplicationRecord
  RECENT_LIMIT = 10

  belongs_to :user
  belongs_to :import

  scope :unread, -> { where(read_at: nil) }
  scope :recent, -> { order(created_at: :desc, id: :desc).limit(RECENT_LIMIT) }

  def read
    update!(read_at: Time.current) unless read?
  end

  def read? = read_at.present?
end
