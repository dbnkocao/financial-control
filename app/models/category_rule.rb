class CategoryRule < ApplicationRecord
  belongs_to :user
  belongs_to :category

  validates :pattern, presence: true, uniqueness: { scope: :user_id, case_sensitive: false }

  scope :by_pattern, -> { order(:pattern) }
end
