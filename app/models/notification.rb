class Notification < ApplicationRecord
  RECENT_LIMIT = 5

  belongs_to :user
  belongs_to :import

  scope :unread, -> { where(read_at: nil) }
  scope :recent, -> { order(created_at: :desc, id: :desc).limit(RECENT_LIMIT) }

  def self.read_all = unread.update_all(read_at: Time.current)

  def read
    update!(read_at: Time.current) unless read?
  end

  def read? = read_at.present?
end
