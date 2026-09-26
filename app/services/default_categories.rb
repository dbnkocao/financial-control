class DefaultCategories
  CATEGORIES = {
    "Mercado" => "expense",
    "Alimentação fora" => "expense",
    "Transporte" => "expense",
    "Moradia" => "expense",
    "Saúde" => "expense",
    "Assinaturas" => "expense",
    "Compras" => "expense",
    "Lazer" => "expense",
    "Educação" => "expense",
    "Pets" => "expense",
    "Outros" => "expense",
    "Transferência" => "transfer",
    "Receita" => "income"
  }.freeze

  # Read from the Nubank account, Nubank card and XP card samples; the trailing
  # space in "Pagamento em " is part of the pattern.
  TRANSFER_RULE_PATTERNS = [
    "Pagamento de fatura",
    "Pagamento em ",
    "Pagamentos Validos Normais",
    "Pagamento de boleto efetuado - BANCO XP"
  ].freeze

  def create_for(user)
    categories = CATEGORIES.map { |name, kind| user.categories.create!(name: name, kind: kind) }
    transfer = categories.find(&:transfer?)

    TRANSFER_RULE_PATTERNS.each do |pattern|
      user.category_rules.create!(category: transfer, pattern: pattern)
    end
  end
end
