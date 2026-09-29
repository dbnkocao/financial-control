# Development data only: a demo user with one account of each import format and the default categories.
return unless Rails.env.development?

user = User.find_or_create_by!(email_address: "demo@example.com") do |new_user|
  new_user.password = "demo-senha-123"
  new_user.password_confirmation = "demo-senha-123"
end

DefaultImportFormats.new.create_for(user) if user.import_formats.none?

{
  "Nubank" => "Conta Nubank",
  "Cartão Nubank" => "Cartão Nubank",
  "Cartão XP com um nome bem comprido para testar a quebra de linha na tabela" => "Cartão XP"
}.each do |name, format_name|
  import_format = user.import_formats.find_by!(name: format_name)
  user.accounts.find_or_create_by!(name: name) { |account| account.import_format = import_format }
end

DefaultCategories.new.create_for(user) if user.categories.none?
