user = create(:user)
create(:account, user: user, name: "Conta Nubank", import_format: create(:import_format, :conta_nubank, user: user))
create(:account, user: user, name: "Cartão Nubank", import_format: create(:import_format, :cartao_nubank, user: user))

{ email_address: user.email_address }
