FactoryBot.define do
  factory :user do
    transient do
      confirmed { true }
    end

    sequence(:email_address) { |n| "usuario#{n}@example.com" }
    password { "senha-segura" }
    password_confirmation { password }

    after(:create) do |user, evaluator|
      user.confirm if evaluator.confirmed
    end

    trait :unconfirmed do
      confirmed { false }
    end
  end
end
