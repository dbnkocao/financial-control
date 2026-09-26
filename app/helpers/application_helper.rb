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

  def field_error(record, attribute)
    if record.errors[attribute].any?
      tag.p(record.errors.full_messages_for(attribute).to_sentence, id: "#{attribute}_error", class: "field-error")
    end
  end
end
