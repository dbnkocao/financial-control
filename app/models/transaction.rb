class Transaction < ApplicationRecord
  belongs_to :account
  belongs_to :import
  belongs_to :category, optional: true

  enum :category_source, { rule: "rule", manual: "manual" }

  before_validation { self.searchable_description = self.class.searchable_text(description) }

  scope :uncategorized, -> { where(category_id: nil) }
  scope :in_reference_month, ->(month) { where(reference_month: month) }
  scope :in_category, ->(category_id) { where(category_id: category_id) }
  scope :in_categories, ->(category_ids) { where(category_id: category_ids) }
  scope :in_accounts, ->(account_ids) { where(account_id: account_ids) }
  scope :occurred_from, ->(date) { where(occurred_on: date..) }
  scope :occurred_until, ->(date) { where(occurred_on: ..date) }
  scope :description_matching, ->(term) {
    if term.to_s.strip.present?
      where("transactions.searchable_description LIKE ? ESCAPE '\\'", "%#{sanitize_sql_like(searchable_text(term.strip))}%")
    end
  }
  scope :recent_first, -> { order(occurred_on: :desc, id: :desc) }
  scope :spending, -> { left_joins(:category).where(category_id: nil, amount_cents: ...0).or(where(categories: { kind: "expense" })) }

  def self.filtered(uncategorized:, month:, category_ids: nil, account_ids: nil, description: nil, from: nil, to: nil)
    relation = recent_first
    relation = relation.uncategorized if uncategorized
    relation = relation.in_reference_month(month) if month
    relation = relation.in_categories(category_ids) unless category_ids.nil?
    relation = relation.in_accounts(account_ids) unless account_ids.nil?
    relation = relation.description_matching(description)
    relation = relation.occurred_from(from) if from
    relation = relation.occurred_until(to) if to
    relation
  end

  # Accent- and case-insensitive form of a description, stored in searchable_description
  # because SQLite has no unaccent() and its LIKE only ignores case for ASCII.
  def self.searchable_text(text) = I18n.transliterate(text.to_s).downcase

  def self.month_from_param(value)
    if value.to_s.match?(/\A\d{4}-(0[1-9]|1[0-2])\z/)
      Date.strptime(value, "%Y-%m")
    end
  end

  def self.date_from_param(value)
    if value.to_s.match?(/\A\d{4}-\d{2}-\d{2}\z/)
      Date.strptime(value, "%Y-%m-%d")
    end
  rescue Date::Error
    nil
  end

  def categorize_manually(category)
    update!(category: category, category_source: :manual)
  end
end
