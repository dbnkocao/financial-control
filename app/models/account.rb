class Account < ApplicationRecord
  belongs_to :user
  belongs_to :import_format
  has_many :imports, dependent: :destroy
  has_many :transactions

  validates :name, presence: true, uniqueness: { scope: :user_id, case_sensitive: false }

  attr_readonly :import_format_id

  scope :alphabetically, -> { order(:name) }

  normalizes :name, with: ->(name) { name.strip }

  def self.import_format_options(user) = user.import_formats.ordered.pluck(:name, :id)
end
