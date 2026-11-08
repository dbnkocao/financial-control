user = create(:user)
create(:import_format, :csv, user: user, name: "Formato livre")
create(:account, user: user, name: "Conta corrente", import_format: create(:import_format, :csv, user: user, name: "Formato em uso"))

{ email_address: user.email_address }
