user = create(:user)
transport = create(:category, user: user, name: "Transporte")
leisure = create(:category, user: user, name: "Lazer")
create(:category_rule, user: user, category: transport, pattern: "UBER")
create(:category_rule, user: user, category: leisure, pattern: "IFOOD")

{ email_address: user.email_address }
