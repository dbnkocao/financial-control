user, account, import = E2eData.ledger
food = create(:category, user: user, name: "Alimentação")
groceries = create(:category, user: user, name: "Mercado", parent: food)
transport = create(:category, user: user, name: "Transporte")

[
  [ "PADARIA", food, -1000, Date.new(2026, 8, 3) ],
  [ "SUPERMERCADO", groceries, -500, Date.new(2026, 8, 10) ],
  [ "UBER AGOSTO", transport, -300, Date.new(2026, 8, 15) ],
  [ "LOJA NOVA", nil, -200, Date.new(2026, 8, 20) ],
  [ "UBER JULHO", transport, -400, Date.new(2026, 7, 15) ]
].each do |description, category, cents, occurred_on|
  create(:transaction, import: import, account: account, description: description, category: category,
    category_source: ("rule" if category), amount_cents: cents, occurred_on: occurred_on, reference_month: occurred_on.beginning_of_month)
end

{ email_address: user.email_address }
