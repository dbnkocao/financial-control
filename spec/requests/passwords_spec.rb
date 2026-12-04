require "rails_helper"

RSpec.describe "Passwords", type: :request do
  include ActiveJob::TestHelper

  let(:user) { create(:user, email_address: "fulano@example.com", password: "senha-antiga") }
  let(:notice) { "Se o e-mail estiver cadastrado, você receberá as instruções" }

  describe "POST /passwords" do
    it "gives the same answer for a registered and an unregistered email" do
      user

      post passwords_path, params: { email_address: "fulano@example.com" }
      expect(response).to redirect_to(new_session_path)
      expect(flash[:notice]).to eq(notice)

      post passwords_path, params: { email_address: "ninguem@example.com" }
      expect(response).to redirect_to(new_session_path)
      expect(flash[:notice]).to eq(notice)
    end

    it "enqueues the reset email with a working edit link for a registered email" do
      user

      expect {
        post passwords_path, params: { email_address: "fulano@example.com" }
      }.to have_enqueued_mail(PasswordsMailer, :reset).with(user)

      perform_enqueued_jobs
      email = ActionMailer::Base.deliveries.last
      link = email.text_part.body.to_s[%r{/passwords/[^/\s]+/edit}]

      expect(email.to).to eq([ "fulano@example.com" ])
      expect(link).to be_present
      get link
      expect(response).to have_http_status(:ok)
    end

    it "enqueues nothing for an unregistered email" do
      user

      expect {
        post passwords_path, params: { email_address: "ninguem@example.com" }
      }.not_to have_enqueued_mail(PasswordsMailer, :reset)
    end
  end

  describe "PATCH /passwords/:token" do
    it "changes the password with a valid token and matching confirmation" do
      patch password_path(user.password_reset_token),
        params: { password: "senha-nova-123", password_confirmation: "senha-nova-123" }

      expect(response).to redirect_to(new_session_path)
      expect(flash[:notice]).to eq("Senha redefinida")
      expect(user.reload.authenticate("senha-nova-123")).to be_truthy
    end

    it "refuses a confirmation that differs without changing the password" do
      token = user.password_reset_token

      patch password_path(token), params: { password: "senha-nova-123", password_confirmation: "outra-senha-123" }

      expect(response).to redirect_to(edit_password_path(token))
      expect(flash[:alert]).to eq("Confirmação da senha não é igual a Senha")
      expect(user.reload.authenticate("senha-antiga")).to be_truthy
    end

    it "refuses a password shorter than 8 characters without changing it" do
      token = user.password_reset_token

      patch password_path(token), params: { password: "curta-1", password_confirmation: "curta-1" }

      expect(response).to redirect_to(edit_password_path(token))
      expect(flash[:alert]).to start_with("Senha é muito curto")
      expect(user.reload.authenticate("senha-antiga")).to be_truthy
    end

    it "refuses a weak password without changing it" do
      token = user.password_reset_token

      patch password_path(token), params: { password: "p@ssw0rd", password_confirmation: "p@ssw0rd" }

      expect(response).to redirect_to(edit_password_path(token))
      expect(flash[:alert]).to eq("Senha é muito comum, escolha outra")
      expect(user.reload.authenticate("senha-antiga")).to be_truthy
    end

    it "refuses a tampered token without changing the password" do
      patch password_path("#{user.password_reset_token}x"),
        params: { password: "senha-nova-123", password_confirmation: "senha-nova-123" }

      expect(response).to redirect_to(new_password_path)
      expect(flash[:alert]).to eq("Link de redefinição inválido ou expirado")
      expect(user.reload.authenticate("senha-antiga")).to be_truthy
    end

    it "refuses an expired token without changing the password" do
      token = user.password_reset_token

      travel 16.minutes do
        patch password_path(token), params: { password: "senha-nova-123", password_confirmation: "senha-nova-123" }
      end

      expect(response).to redirect_to(new_password_path)
      expect(flash[:alert]).to eq("Link de redefinição inválido ou expirado")
      expect(user.reload.authenticate("senha-antiga")).to be_truthy
    end
  end
end
