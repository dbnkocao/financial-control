user, account, import = E2eData.ledger
category = create(:category, user: user, name: "Transporte")
create(:transaction, import: import, account: account, description: "UBER TRIP", category: category, category_source: "rule")

{ email_address: user.email_address }
