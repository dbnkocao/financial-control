class CategoryRule < ApplicationRecord
  belongs_to :user
  belongs_to :category

  validates :pattern, presence: true
end
