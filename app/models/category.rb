class Category < ApplicationRecord
  KINDS = %w[expense transfer income].freeze

  belongs_to :user
  has_many :category_rules, dependent: :destroy
  has_many :transactions

  validates :name, presence: true, uniqueness: { scope: :user_id, case_sensitive: false }

  enum :kind, KINDS.index_with(&:itself), validate: true

  scope :ordered, -> { in_order_of(:kind, KINDS).order(:name) }

  normalizes :name, with: ->(name) { name.strip }

  def self.kind_options = KINDS.map { |kind| [ kind_label_for(kind), kind ] }
  def self.kind_label_for(kind) = I18n.t(kind, scope: "categories.kinds")

  def kind_label = self.class.kind_label_for(kind)
end
