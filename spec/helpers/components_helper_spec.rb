require "rails_helper"

RSpec.describe ComponentsHelper, type: :helper do
  describe "#field_tag" do
    def render_field(record, attribute, **options)
      html = helper.form_with(model: record, url: "/test") { |form| helper.field_tag(form, attribute, **options) }
      Nokogiri::HTML.fragment(html)
    end

    it "links the label to the field" do
      field = render_field(User.new, :email_address, type: :email_field)

      input = field.at_css("input[type=email]")
      expect(field.at_css("label")["for"]).to eq(input["id"])
      expect(field.at_css("label").text.strip).to eq("E-mail")
    end

    it "marks an invalid field and links it to its error message" do
      user = User.new(email_address: "")
      user.validate

      field = render_field(user, :email_address, type: :email_field)

      input = field.at_css("input[type=email]")
      expect(input["aria-invalid"]).to eq("true")
      expect(input["aria-describedby"]).to eq("email_address_error")
      expect(field.at_css("#email_address_error").text).to include("E-mail não pode ficar em branco")
    end

    it "renders neither aria-invalid nor an error message for a valid field" do
      field = render_field(User.new(email_address: "fulano@example.com"), :email_address, type: :email_field)

      expect(field.at_css("input")["aria-invalid"]).to be_nil
      expect(field.at_css("#email_address_error")).to be_nil
    end

    it "shows every error of the attribute in the same message" do
      account = Account.new
      account.errors.add(:name, "primeiro erro")
      account.errors.add(:name, "segundo erro")

      message = render_field(account, :name).at_css("#name_error").text

      expect(message).to include("primeiro erro").and include("segundo erro")
    end

    it "shows a hint and links the field to it" do
      field = render_field(Account.new, :name, hint: "Como a conta aparece nas listas.")

      expect(field.at_css("#name_hint").text).to eq("Como a conta aparece nas listas.")
      expect(field.at_css("input")["aria-describedby"]).to eq("name_hint")
      expect(field.at_css("input")["aria-invalid"]).to be_nil
    end

    it "links an invalid field to both its hint and its error" do
      account = Account.new
      account.errors.add(:name, "não pode ficar em branco")

      field = render_field(account, :name, hint: "Como a conta aparece nas listas.")

      expect(field.at_css("input")["aria-describedby"]).to eq("name_hint name_error")
      expect(field.at_css("input")["aria-invalid"]).to eq("true")
    end

    it "adds a show password toggle to a revealable field" do
      field = render_field(User.new, :password, type: :password_field, revealable: true)

      input = field.at_css("[data-controller=password-visibility] input[type=password]")
      button = field.at_css("[data-controller=password-visibility] button[type=button]")
      expect(input["data-password-visibility-target"]).to eq("input")
      expect(button["aria-label"]).to eq("Mostrar senha")
      expect(button["aria-pressed"]).to eq("false")
      expect(button["aria-controls"]).to eq(input["id"])
    end

    it "renders no show password toggle without revealable" do
      field = render_field(User.new, :password, type: :password_field)

      expect(field.at_css("[data-controller=password-visibility]")).to be_nil
      expect(field.at_css("button")).to be_nil
    end

    it "renders no hint element without a hint" do
      field = render_field(Account.new, :name)

      expect(field.at_css("#name_hint")).to be_nil
      expect(field.at_css("input")["aria-describedby"]).to be_nil
    end

    it "renders a select with the given choices" do
      field = render_field(Category.new, :kind, choices: Category.kind_options)

      expect(field.css("select option").map(&:text)).to include("Despesa", "Receita")
      expect(field.at_css("label")["for"]).to eq(field.at_css("select")["id"])
    end
  end

  def fragment(html) = Nokogiri::HTML.fragment(html)

  describe "#card_tag" do
    it "wraps the content in a card" do
      card = fragment(helper.card_tag { "Conteúdo" }).at_css("[data-component=card]")

      expect(card.text).to include("Conteúdo")
      expect(card["class"].split).to include("max-w-md")
    end

    it "uses the given width" do
      card = fragment(helper.card_tag(width: "max-w-3xl") { "Conteúdo" }).at_css("[data-component=card]")

      expect(card["class"].split).to include("max-w-3xl")
      expect(card["class"].split).not_to include("max-w-md")
    end
  end

  describe "#link_button_tag" do
    it "renders a link styled as a button, with a distinct look per variant" do
      primary = fragment(helper.link_button_tag("Nova conta", "/accounts/new")).at_css("a")
      secondary = fragment(helper.link_button_tag("Editar", "/accounts/1/edit", variant: :secondary)).at_css("a")

      expect(primary["href"]).to eq("/accounts/new")
      expect(primary.text).to eq("Nova conta")
      expect(primary["class"]).to eq(helper.button_classes(:primary))
      expect(secondary["class"]).to eq(helper.button_classes(:secondary))
      expect(primary["class"]).not_to eq(secondary["class"])
    end

    it "renders only the icon when given one, keeping the text as accessible name and tooltip" do
      link = fragment(helper.link_button_tag("Editar", "/accounts/1/edit", variant: :secondary, icon: "pencil-square")).at_css("a")

      expect(link.at_css("svg[data-component=icon]")).to be_present
      expect(link.at_css("span.sr-only").text).to eq("Editar")
      expect(link["title"]).to eq("Editar")
      expect(link["class"]).to eq(helper.button_classes(:secondary, icon: true))
    end
  end

  describe "#action_button_tag" do
    it "renders a form with the method and the confirmation" do
      html = fragment(helper.action_button_tag("Apagar", "/accounts/1", method: :delete, variant: :danger, confirm: "Tem certeza?"))

      form = html.at_css("form[action='/accounts/1']")
      expect(form["data-turbo-confirm"]).to eq("Tem certeza?")
      expect(form.at_css("input[name=_method]")["value"]).to eq("delete")
      expect(form.at_css("button").text).to eq("Apagar")
      expect(form.at_css("button")["class"]).to eq(helper.button_classes(:danger))
    end

    it "renders only the icon when given one, keeping the text as accessible name and tooltip" do
      form = fragment(helper.action_button_tag("Apagar", "/accounts/1", method: :delete, variant: :danger,
        confirm: "Tem certeza?", icon: "trash")).at_css("form")

      button = form.at_css("button")
      expect(form["data-turbo-confirm"]).to eq("Tem certeza?")
      expect(button.at_css("svg[data-component=icon]")).to be_present
      expect(button.at_css("span.sr-only").text).to eq("Apagar")
      expect(button["title"]).to eq("Apagar")
      expect(button["class"]).to eq(helper.button_classes(:danger, icon: true))
    end

    it "renders no confirmation when none is given" do
      form = fragment(helper.action_button_tag("Sair", "/session", method: :delete)).at_css("form")

      expect(form["data-turbo-confirm"]).to be_nil
    end
  end

  describe "#table_tag" do
    it "renders one header per column and lets cells wrap long text" do
      html = fragment(helper.table_tag(headers: [ "Nome", "Tipo" ]) { helper.tag.tr { helper.tag.td("Nubank") } })

      table = html.at_css("table")
      expect(table.css("th").map { |th| th.text.strip }).to eq([ "Nome", "Tipo" ])
      expect(table.at_css("tbody td").text).to eq("Nubank")
      expect(table["class"]).to include("break-words")
      expect(table.css("th[class*=sticky]")).to be_empty
    end

    it "keeps cells on one line and pins the first and last columns when sticky_edges is set" do
      html = fragment(helper.table_tag(headers: [ "Categoria", "08/2026", "Total" ], sticky_edges: true) { "" })

      table = html.at_css("table")
      expect(table.parent["class"]).to include("overflow-x-auto")
      expect(table["class"]).to include("whitespace-nowrap")
      expect(table["class"]).not_to include("break-words")
      first, middle, last = table.css("th").map { |th| th["class"].split }
      expect(first).to include("sticky", "left-0")
      expect(middle).not_to include("sticky")
      expect(last).to include("sticky", "right-0")
    end
  end

  describe "#empty_state_tag" do
    it "shows the message and the action" do
      html = fragment(helper.empty_state_tag("Nenhuma conta cadastrada") { helper.link_to("Nova conta", "/accounts/new") })

      empty = html.at_css("[data-component=empty-state]")
      expect(empty.text).to include("Nenhuma conta cadastrada")
      expect(empty.at_css("a[href='/accounts/new']").text).to eq("Nova conta")
    end
  end
end
