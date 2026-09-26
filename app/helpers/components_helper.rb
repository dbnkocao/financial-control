module ComponentsHelper
  def field_tag(form, attribute, type: :text_field, label: nil, choices: nil, **options)
    render "components/field", form: form, attribute: attribute, type: type, label: label, choices: choices, options: options
  end
end
