class Category < ApplicationRecord
  KINDS = %w[expense transfer income].freeze
  RESERVED_NAMES = [ ReportChart::UNCATEGORIZED_LABEL, ReportChart::OTHERS_LABEL ].freeze

  belongs_to :user
  belongs_to :parent, class_name: "Category", optional: true
  has_many :category_rules, dependent: :destroy
  has_many :transactions
  has_many :subcategories, class_name: "Category", foreign_key: :parent_id, dependent: :destroy, inverse_of: :parent

  validates :name, presence: true, uniqueness: { scope: :user_id, case_sensitive: false }
  validate :name_is_not_reserved
  validate :parent_is_top_level
  validate :parent_is_not_self
  validate :cannot_become_subcategory_with_children

  enum :kind, KINDS.index_with(&:itself), validate: true

  before_validation :inherit_kind_from_parent, if: -> { parent_id.present? }

  scope :ordered, -> { in_order_of(:kind, KINDS).order(:name) }
  scope :top_level, -> { where(parent_id: nil) }

  normalizes :name, with: ->(name) { name.strip }

  def self.kind_options = KINDS.map { |kind| [ kind_label_for(kind), kind ] }
  def self.kind_label_for(kind) = I18n.t(kind, scope: "categories.kinds")

  def self.grouped_for(user)
    user.categories.top_level.ordered.flat_map { |category| [ category, *category.subcategories.ordered ] }
  end

  def self.parent_options_for(user, excluding:)
    user.categories.top_level.where.not(id: excluding.id).order(:name).map { |category| [ category.name, category.id ] }
  end

  def kind_label = self.class.kind_label_for(kind)

  def self_and_subcategory_ids = [ id, *subcategories.pluck(:id) ]

  def subcategory? = parent_id.present?
  def select_label = subcategory? ? "— #{name}" : name

  private

    def inherit_kind_from_parent
      self.kind = parent.kind if parent
    end

    def name_is_not_reserved
      errors.add(:name, "é reservado pelo sistema") if RESERVED_NAMES.any? { |reserved| reserved.casecmp?(name.to_s) }
    end

    def parent_is_top_level
      errors.add(:parent_id, "não pode ser uma subcategoria") if parent&.parent_id.present?
    end

    def parent_is_not_self
      errors.add(:parent_id, "não pode ser a própria categoria") if parent_id.present? && parent_id == id
    end

    def cannot_become_subcategory_with_children
      errors.add(:parent_id, "não pode virar subcategoria porque já tem subcategorias") if parent_id.present? && subcategories.exists?
    end
end
