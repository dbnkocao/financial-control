FactoryBot.define do
  factory :notification do
    import
    user { import.user }
  end
end
