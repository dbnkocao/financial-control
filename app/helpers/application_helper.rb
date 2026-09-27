module ApplicationHelper
  APP_NAME = "Controle de Gastos"

  def page_title
    if content_for?(:title)
      "#{content_for(:title)} · #{APP_NAME}"
    else
      APP_NAME
    end
  end

  def nav_link_tag(text, url, section:)
    current = controller_name == section.to_s
    link_to text, url,
      aria: { current: ("page" if current) },
      class: class_names("text-sm font-medium", current ? "text-emerald-800 underline underline-offset-4" : "text-gray-600 hover:text-gray-900")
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
end
