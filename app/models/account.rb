class Account < ApplicationRecord
  belongs_to :user
  belongs_to :import_format, optional: true
  has_many :imports, dependent: :destroy
  has_many :transactions

  validates :name, presence: true, uniqueness: { scope: :user_id, case_sensitive: false }
  validate :import_format_presence

  attr_readonly :import_format_id

  scope :alphabetically, -> { order(:name) }

  normalizes :name, with: ->(name) { name.strip }

  def self.import_format_options(user) = user.import_formats.ordered.pluck(:name, :id)

  private
    # A plain `belongs_to :import_format` attaches its presence error to :import_format,
    # not :import_format_id — the form field's actual name. This attaches to the field
    # instead, while still checking the association reader (not the raw column) so an
    # unsaved, in-memory associated record (e.g. FactoryBot's build(:account)) still counts.
    def import_format_presence
      errors.add(:import_format_id, :blank) if import_format.nil?
    end
end
