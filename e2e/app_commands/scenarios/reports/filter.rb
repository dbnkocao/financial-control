user, account, import = E2eData.ledger
groceries = create(:category, user: user, name: "Mercado")
produce = create(:category, user: user, name: "Hortifruti", parent: groceries)
transport = create(:category, user: user, name: "Transporte")
[ [ groceries, -1000 ], [ produce, -200 ], [ transport, -300 ] ].each do |category, cents|
  create(:transaction, import: import, account: account, category: category, category_source: "rule",
    amount_cents: cents, reference_month: Date.new(2026, 8, 1))
end

{ email_address: user.email_address, groceries_id: groceries.id }
