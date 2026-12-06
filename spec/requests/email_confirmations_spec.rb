require "rails_helper"

RSpec.describe "EmailConfirmations", type: :request do
  include ActiveJob::TestHelper

  let(:user) { create(:user, :unconfirmed, email_address: "fulano@example.com") }
  let(:token) { user.generate_token_for(:email_confirmation) }
  let(:notice) { "Se o e-mail estiver aguardando confirmação, você receberá um novo link" }

  describe "GET /email_confirmations/new" do
    it "shows the resend form filled with the given email" do
      get new_email_confirmation_path(email_address: "fulano@example.com")

      expect(response).to have_http_status(:ok)
      assert_select "form[action=?] input[name=email_address][value=?]", email_confirmations_path, "fulano@example.com"
    end
  end

  describe "POST /email_confirmations" do
    it "enqueues a new link for an unconfirmed user" do
      user

      expect {
        post email_confirmations_path, params: { email_address: "fulano@example.com" }
      }.to have_enqueued_mail(EmailConfirmationsMailer, :confirm).with(user)

      expect(response).to redirect_to(new_session_path)
      expect(flash[:notice]).to eq(notice)
    end

    it "gives the same answer and enqueues nothing for an unknown or already confirmed email" do
      create(:user, email_address: "ativo@example.com")

      %w[ ninguem@example.com ativo@example.com ].each do |email_address|
        expect {
          post email_confirmations_path, params: { email_address: }
        }.not_to have_enqueued_mail(EmailConfirmationsMailer, :confirm)

        expect(response).to redirect_to(new_session_path)
        expect(flash[:notice]).to eq(notice)
      end
    end
  end

  describe "GET /email_confirmations/:token/edit" do
    it "shows the activation button without confirming yet" do
      get edit_email_confirmation_path(token)

      expect(response).to have_http_status(:ok)
      assert_select "form[action=?]", email_confirmation_path(token)
      expect(user.reload).not_to be_confirmed
    end

    it "redirects a tampered token to the resend form" do
      get edit_email_confirmation_path("#{token}x")

      expect(response).to redirect_to(new_email_confirmation_path)
      expect(flash[:alert]).to eq("Link de confirmação inválido ou expirado")
    end
  end

  describe "PATCH /email_confirmations/:token" do
    it "confirms the user, opens a session and redirects to the new account page" do
      expect { patch email_confirmation_path(token) }.to change(Session, :count).by(1)

      expect(response).to redirect_to(new_account_path)
      expect(user.reload).to be_confirmed
      expect(Session.last.user).to eq(user)
      expect(cookies[:session_id]).to be_present
    end

    it "refuses an expired token without confirming" do
      token

      travel User::EMAIL_CONFIRMATION_EXPIRES_IN + 1.minute do
        patch email_confirmation_path(token)
      end

      expect(response).to redirect_to(new_email_confirmation_path)
      expect(flash[:alert]).to eq("Link de confirmação inválido ou expirado")
      expect(user.reload).not_to be_confirmed
    end

    it "sends an already confirmed user to sign in without a session" do
      token
      user.confirm

      expect { patch email_confirmation_path(token) }.not_to change(Session, :count)

      expect(response).to redirect_to(new_session_path)
      expect(flash[:notice]).to eq("Conta já ativada. Entre com seu e-mail e senha.")
    end

    it "lets the user sign in after the registration link is used" do
      post registration_path, params: { user: { email_address: "nova@example.com", password: "senha-segura", password_confirmation: "senha-segura" } }
      perform_enqueued_jobs
      link = ActionMailer::Base.deliveries.last.text_part.body.to_s[%r{/email_confirmations/[^/\s]+/edit}]

      get link
      expect(response).to have_http_status(:ok)
      patch link.delete_suffix("/edit")

      expect(response).to redirect_to(new_account_path)
      expect(User.find_by!(email_address: "nova@example.com")).to be_confirmed
    end
  end
end
