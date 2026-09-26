FactoryBot.define do
  factory :category_rule do
    category
    user { category.user }
    sequence(:pattern) { |n| "Padrão #{n}" }
  end
end
