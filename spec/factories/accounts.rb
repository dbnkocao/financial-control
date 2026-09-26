FactoryBot.define do
  factory :account do
    user
    sequence(:name) { |n| "Conta #{n}" }
    kind { "nubank_checking" }
  end
end
