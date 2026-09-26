FactoryBot.define do
  factory :user do
    sequence(:email_address) { |n| "usuario#{n}@example.com" }
    password { "senha-segura" }
    password_confirmation { password }
  end
end
