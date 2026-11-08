user, account, import = E2eData.ledger
create(:category, user: user, name: "Transporte")
create(:transaction, import: import, account: account, description: "UBER TRIP")

{ email_address: user.email_address }
