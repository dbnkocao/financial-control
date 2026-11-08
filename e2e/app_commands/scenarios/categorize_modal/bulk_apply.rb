user, account, import = E2eData.ledger
create(:category, user: user, name: "Transporte")
[ "UBER TRIP 01", "UBER TRIP 02", "PADARIA" ].each do |description|
  create(:transaction, import: import, account: account, description: description)
end

{ email_address: user.email_address }
