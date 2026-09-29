FactoryBot.define do
  factory :account do
    user
    sequence(:name) { |n| "Conta #{n}" }
    import_format { association :import_format, :csv, user: user }
  end
end
