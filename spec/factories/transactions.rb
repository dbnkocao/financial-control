FactoryBot.define do
  factory :transaction do
    account { import.account }
    import
    occurred_on { Date.current }
    reference_month { Date.current.beginning_of_month }
    sequence(:description) { |n| "Transação #{n}" }
    amount_cents { -1000 }
  end
end
