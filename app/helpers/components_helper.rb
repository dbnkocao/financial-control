module ComponentsHelper
  BUTTON_BASE = "inline-flex items-center justify-center rounded-md px-4 py-2 text-sm font-semibold shadow-sm focus:outline-none focus:ring-2 focus:ring-offset-2"
  BUTTON_VARIANTS = {
    primary: "bg-emerald-700 text-white hover:bg-emerald-800 focus:ring-emerald-600",
    secondary: "bg-white text-gray-700 ring-1 ring-inset ring-gray-300 hover:bg-gray-50 focus:ring-gray-400",
    danger: "bg-white text-red-700 ring-1 ring-inset ring-red-300 hover:bg-red-50 focus:ring-red-500"
  }.freeze

  def field_tag(form, attribute, type: :text_field, label: nil, choices: nil, hint: nil, **options)
    render "components/field", form: form, attribute: attribute, type: type, label: label, choices: choices, hint: hint, options: options
  end

  def icon_tag(name, **options)
    render "components/icon", name: name, **options
  end

  def sidebar_link_tag(text, url, sections:, icon: nil)
    current = Array(sections).map(&:to_s).include?(controller_name)
    classes = class_names(
      "flex items-center gap-3 rounded-md px-3 py-2 text-sm font-medium",
      current ? "bg-emerald-50 text-emerald-800" : "text-gray-600 hover:bg-gray-50 hover:text-gray-900"
    )

    link_to url, aria: { current: ("page" if current) }, class: classes do
      safe_join([ (icon_tag(icon, class: "h-5 w-5 shrink-0") if icon), text ].compact)
    end
  end

  def card_tag(width: "max-w-md", &block)
    render layout: "components/card", locals: { width: width }, &block
  end

  def table_tag(headers:, sticky_edges: false, &block)
    render layout: "components/table", locals: { headers: headers, sticky_edges: sticky_edges }, &block
  end

  def empty_state_tag(message, &block)
    render layout: "components/empty_state", locals: { message: message }, &block
  end

  def pagination_tag(collection)
    paginate collection
  end

  def button_classes(variant = :primary)
    "#{BUTTON_BASE} #{BUTTON_VARIANTS.fetch(variant)}"
  end

  def link_button_tag(text, url, variant: :primary)
    link_to text, url, class: button_classes(variant)
  end

  def action_button_tag(text, url, method:, variant: :secondary, confirm: nil)
    button_to text, url, method: method, class: button_classes(variant), form: { data: { turbo_confirm: confirm } }
  end
end
