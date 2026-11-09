user, account, import = E2eData.ledger
groceries = create(:category, user: user, name: "Mercado")
produce = create(:category, user: user, name: "Hortifruti", parent: groceries)
transport = create(:category, user: user, name: "Transporte")
refunds = create(:category, user: user, name: "Lazer")
[ [ groceries, -1000, 7 ], [ produce, -700, 8 ], [ transport, -2000, 8 ], [ refunds, 3000, 8 ] ].each do |category, cents, number|
  create(:transaction, import: import, account: account, category: category, category_source: "rule",
    amount_cents: cents, reference_month: Date.new(2026, number, 1))
end

{ email_address: user.email_address }
