module ApplicationHelper
  def field_error(record, attribute)
    if record.errors[attribute].any?
      tag.p(record.errors.full_messages_for(attribute).to_sentence, id: "#{attribute}_error", class: "field-error")
    end
  end
end
