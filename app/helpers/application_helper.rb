module ApplicationHelper
  APP_NAME = "Controle de Gastos"

  def page_title
    if content_for?(:title)
      "#{content_for(:title)} · #{APP_NAME}"
    else
      APP_NAME
    end
  end

  def money(cents)
    number_to_currency(cents.to_d / 100)
  end

  def month_param(month) = month.strftime("%Y-%m")

  def spending_transactions_path(category, month)
    if category
      transactions_path(month: month_param(month), category_id: category.id)
    else
      transactions_path(uncategorized: 1, month: month_param(month))
    end
  end

  def category_delete_confirm(category)
    if category.subcategories.any?
      "Apagar a categoria #{category.name}? As subcategorias dela também são apagadas, e as transações de todas voltam para Sem categoria."
    else
      "Apagar a categoria #{category.name}? As transações dela voltam para Sem categoria."
    end
  end
end
