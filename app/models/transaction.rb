class Transaction < ApplicationRecord
  belongs_to :account
  belongs_to :import
  belongs_to :category, optional: true

  enum :category_source, { rule: "rule", manual: "manual" }
end
