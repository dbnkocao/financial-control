user, account, import = E2eData.ledger
category = create(:category, user: user, name: "Transporte")
create(:category_rule, user: user, category: category, pattern: "uber trip")
create(:transaction, import: import, account: account, description: "UBER TRIP 01")

{ email_address: user.email_address }
