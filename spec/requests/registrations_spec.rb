require "rails_helper"

RSpec.describe "Registrations", type: :request do
  let(:valid_params) do
    { user: { email_address: "fulano@example.com", password: "senha-segura", password_confirmation: "senha-segura" } }
  end

  def register(overrides = {})
    post registration_path, params: { user: valid_params[:user].merge(overrides) }
  end

  it "creates an unconfirmed user without a session and redirects to sign in" do
    expect { register }.to change(User, :count).by(1).and not_change(Session, :count)

    expect(response).to redirect_to(new_session_path)
    expect(flash[:notice]).to eq("Enviamos um link para fulano@example.com. Confirme o e-mail para ativar sua conta.")
    expect(User.find_by!(email_address: "fulano@example.com")).not_to be_confirmed
    expect(cookies[:session_id]).to be_blank
  end

  it "enqueues the confirmation email" do
    expect { register }.to have_enqueued_mail(EmailConfirmationsMailer, :confirm)
  end

  it "responds 422 when the email is already registered after normalization" do
    create(:user, email_address: "fulano@example.com")

    expect { register(email_address: " Fulano@Example.com ") }.not_to change(User, :count)

    expect(response).to have_http_status(:unprocessable_content)
    assert_select "#email_address_error", text: /E-mail já cadastrado/
  end

  it "responds 422 when the confirmation differs" do
    expect { register(password_confirmation: "outra-senha") }.not_to change(User, :count)

    expect(response).to have_http_status(:unprocessable_content)
    assert_select "#password_confirmation_error"
  end

  it "responds 422 when the password is shorter than 8 characters" do
    expect { register(password: "curta12", password_confirmation: "curta12") }.not_to change(User, :count)

    expect(response).to have_http_status(:unprocessable_content)
    assert_select "#password_error"
  end

  it "responds 422 when the password has no special character" do
    expect { register(password: "senhasegura1", password_confirmation: "senhasegura1") }.not_to change(User, :count)

    expect(response).to have_http_status(:unprocessable_content)
    assert_select "#password_error", text: /caractere especial/
  end

  it "responds 422 when the password is common" do
    expect { register(password: "p@ssw0rd", password_confirmation: "p@ssw0rd") }.not_to change(User, :count)

    expect(response).to have_http_status(:unprocessable_content)
    assert_select "#password_error", text: /muito comum/
  end

  it "responds 422 when the password has more than 72 bytes" do
    password = "á" * 36 + "a"

    expect { register(password: password, password_confirmation: password) }.not_to change(User, :count)

    expect(response).to have_http_status(:unprocessable_content)
    assert_select "#password_error"
  end

  it "responds 422 when the email has no email format" do
    expect { register(email_address: "sem-arroba") }.not_to change(User, :count)

    expect(response).to have_http_status(:unprocessable_content)
    assert_select "#email_address_error"
  end

  it "responds 422 when the email is blank" do
    expect { register(email_address: "") }.not_to change(User, :count)

    expect(response).to have_http_status(:unprocessable_content)
    assert_select "#email_address_error"
  end

  it "shows the registration form to a signed-in user" do
    sign_in_as create(:user)

    get new_registration_path

    expect(response).to have_http_status(:ok)
    assert_select "form[action=?]", registration_path
  end

  it "gives the new user the default categories and rules" do
    register

    user = User.find_by!(email_address: "fulano@example.com")
    expect(user.categories.count).to eq(13)
    expect(user.category_rules.count).to eq(4)
  end

  it "gives the new user the default import formats" do
    register

    user = User.find_by!(email_address: "fulano@example.com")
    expect(user.import_formats.pluck(:name)).to contain_exactly("Conta Nubank", "Cartão Nubank", "Cartão XP")
  end
end
