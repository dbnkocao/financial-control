class Account < ApplicationRecord
  belongs_to :user
  has_many :imports, dependent: :destroy
  has_many :transactions

  validates :name, presence: true, uniqueness: { scope: :user_id, case_sensitive: false }

  enum :kind, { nubank_checking: "nubank_checking", nubank_card: "nubank_card", xp_card: "xp_card" }, validate: true

  attr_readonly :kind

  scope :alphabetically, -> { order(:name) }

  normalizes :name, with: ->(name) { name.strip }

  def self.kind_options = kinds.keys.map { |kind| [ kind_label_for(kind), kind ] }
  def self.kind_label_for(kind) = I18n.t(kind, scope: "accounts.kinds")

  def kind_label = self.class.kind_label_for(kind)
end
