user = create(:user)
account = create(:account, user: user, name: "Conta Nubank", import_format: create(:import_format, :conta_nubank, user: user))
fixture = Rails.root.join("spec/fixtures/files/nubank_checking.csv")
first, second = Array.new(2) do
  import = build(:import, user: user, account: account)
  import.file.attach(io: fixture.open, filename: fixture.basename.to_s, content_type: "text/csv")
  import.save!
  import
end

{ email_address: user.email_address, import_id: first.id, second_import_id: second.id }
