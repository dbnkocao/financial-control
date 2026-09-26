FactoryBot.define do
  factory :category do
    user
    sequence(:name) { |n| "Categoria #{n}" }
    kind { "expense" }
  end
end
