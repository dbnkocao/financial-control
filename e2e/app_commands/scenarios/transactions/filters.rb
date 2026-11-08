user = create(:user)
checking = create(:account, user: user, name: "Conta corrente")
card = create(:account, user: user, name: "Cartão")
checking_import = create(:import, account: checking)
card_import = create(:import, account: card)
food = create(:category, user: user, name: "Alimentação")
groceries = create(:category, user: user, name: "Mercado", parent: food)
transport = create(:category, user: user, name: "Transporte")

[
  [ checking_import, "PADARIA", food, Date.new(2026, 8, 3) ],
  [ checking_import, "SUPERMERCADO", groceries, Date.new(2026, 8, 10) ],
  [ card_import, "UBER TRIP", transport, Date.new(2026, 8, 15) ],
  [ card_import, "LOJA NOVA", nil, Date.new(2026, 9, 1) ]
].each do |import, description, category, occurred_on|
  create(:transaction, import: import, account: import.account, description: description, category: category,
    category_source: ("rule" if category), occurred_on: occurred_on, reference_month: occurred_on.beginning_of_month)
end

{ email_address: user.email_address }
