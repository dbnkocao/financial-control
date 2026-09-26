# Development data only: a demo user with one account of each kind and the default categories.
return unless Rails.env.development?

user = User.find_or_create_by!(email_address: "demo@example.com") do |new_user|
  new_user.password = "demo-senha-123"
  new_user.password_confirmation = "demo-senha-123"
end

{
  "Nubank" => "nubank_checking",
  "Cartão Nubank" => "nubank_card",
  "Cartão XP com um nome bem comprido para testar a quebra de linha na tabela" => "xp_card"
}.each do |name, kind|
  user.accounts.find_or_create_by!(name: name) { |account| account.kind = kind }
end

DefaultCategories.new.create_for(user) if user.categories.none?
