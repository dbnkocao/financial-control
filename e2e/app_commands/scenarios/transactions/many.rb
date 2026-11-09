user, account, import = E2eData.ledger
category = create(:category, user: user, name: "Transporte")
25.times do |n|
  create(:transaction, import: import, account: account, description: format("UBER %02d", n + 1), category: category,
    category_source: "rule", occurred_on: Date.new(2026, 8, 1) + n)
end

{ email_address: user.email_address }
