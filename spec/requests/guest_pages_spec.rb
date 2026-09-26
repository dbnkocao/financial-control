require "rails_helper"

RSpec.describe "Guest pages", type: :request do
  let(:user) { create(:user, email_address: "fulano@example.com") }

  def guest_pages
    {
      "login" => new_session_path,
      "registration" => new_registration_path,
      "forgot password" => new_password_path,
      "new password" => edit_password_path(user.password_reset_token)
    }
  end

  it "renders every guest page inside the card component" do
    guest_pages.each do |name, path|
      get path

      expect(response).to have_http_status(:ok), name
      assert_select "[data-component=card] form", 1
    end
  end

  it "links every visible field of the guest pages to a label" do
    guest_pages.each do |name, path|
      get path

      inputs = css_select("form input:not([type=hidden]):not([type=submit])")
      expect(inputs).not_to be_empty, name
      inputs.each do |input|
        expect(css_select("label[for='#{input["id"]}']")).to be_present, "#{name}: #{input["name"]}"
        expect(css_select("[data-component=field] ##{input["id"]}")).to be_present, "#{name}: #{input["name"]} outside the field component"
      end
    end
  end

  it "marks the email field as invalid and links it to the error on a repeated registration" do
    user

    post registration_path, params: {
      user: { email_address: "fulano@example.com", password: "senha-segura", password_confirmation: "senha-segura" }
    }

    assert_select "#user_email_address[aria-invalid=true][aria-describedby=email_address_error]"
    assert_select "#email_address_error", text: /E-mail já cadastrado/
  end
end
