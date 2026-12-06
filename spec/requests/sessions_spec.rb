require "rails_helper"

RSpec.describe "Sessions", type: :request do
  let(:user) { create(:user, email_address: "fulano@example.com", password: "senha-segura") }

  describe "POST /session" do
    it "opens a session and redirects to root with valid credentials" do
      user

      expect {
        post session_path, params: { email_address: "fulano@example.com", password: "senha-segura" }
      }.to change(Session, :count).by(1)

      expect(response).to have_http_status(:found)
      expect(response).to redirect_to(root_url)
      expect(Session.last.user).to eq(user)
      expect(cookies[:session_id]).to be_present
    end

    it "responds 422 with the same message for an unknown email and a wrong password, without a session" do
      user
      attempts = [
        { email_address: "ninguem@example.com", password: "senha-segura" },
        { email_address: "fulano@example.com", password: "senha-errada" }
      ]

      bodies = attempts.map do |params|
        expect { post session_path, params: params }.not_to change(Session, :count)
        expect(response).to have_http_status(:unprocessable_content)
        response.body
      end

      expect(bodies).to all(include("E-mail ou senha inválidos"))
      expect(cookies[:session_id]).to be_blank
    end

    it "responds 422 without a session for an unconfirmed user with the right password" do
      create(:user, :unconfirmed, email_address: "pendente@example.com")

      expect {
        post session_path, params: { email_address: "pendente@example.com", password: "senha-segura" }
      }.not_to change(Session, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Confirme seu e-mail para entrar")
      assert_select "a[href=?]", new_email_confirmation_path(email_address: "pendente@example.com")
      expect(cookies[:session_id]).to be_blank
    end

    it "refuses the 11th attempt within 3 minutes even with valid credentials" do
      user
      10.times { post session_path, params: { email_address: "fulano@example.com", password: "senha-errada" } }

      expect {
        post session_path, params: { email_address: "fulano@example.com", password: "senha-segura" }
      }.not_to change(Session, :count)

      expect(response).to redirect_to(new_session_path)
      expect(flash[:alert]).to eq("Tente novamente mais tarde.")
    end

    it "still refuses a valid login just before the 3-minute window ends" do
      user
      10.times { post session_path, params: { email_address: "fulano@example.com", password: "senha-errada" } }

      travel 3.minutes - 1.second do
        expect {
          post session_path, params: { email_address: "fulano@example.com", password: "senha-segura" }
        }.not_to change(Session, :count)
      end

      expect(response).to redirect_to(new_session_path)
      expect(flash[:alert]).to eq("Tente novamente mais tarde.")
    end

    it "accepts attempts again once the 3-minute window has passed" do
      user
      10.times { post session_path, params: { email_address: "fulano@example.com", password: "senha-errada" } }

      travel 3.minutes + 1.second do
        expect {
          post session_path, params: { email_address: "fulano@example.com", password: "senha-segura" }
        }.to change(Session, :count).by(1)
      end
    end
  end

  describe "GET /session/new" do
    it "shows the login form to a signed-in user" do
      sign_in_as user

      get new_session_path

      expect(response).to have_http_status(:ok)
      assert_select "form[action=?]", session_path
    end
  end

  describe "DELETE /session" do
    it "destroys the session and redirects to the login page" do
      sign_in_as user

      expect { delete session_path }.to change(Session, :count).by(-1)

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(new_session_path)
    end

    it "redirects a visitor without a session to the login page" do
      other_session = create(:user).sessions.create!

      expect { delete session_path }.not_to change(Session, :count)

      expect(response).to have_http_status(:found)
      expect(response).to redirect_to(new_session_path)
      expect(other_session.reload).to be_persisted
    end
  end
end
