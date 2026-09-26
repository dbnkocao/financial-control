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

    it "renders a select with the given choices" do
      field = render_field(Account.new, :kind, choices: Account.kind_options)

      expect(field.css("select option").map(&:text)).to include("Conta Nubank", "Cartão XP")
      expect(field.at_css("label")["for"]).to eq(field.at_css("select")["id"])
    end
  end
end
