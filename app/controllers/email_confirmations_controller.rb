class EmailConfirmationsController < ApplicationController
  allow_unauthenticated_access
  before_action :set_user_by_token, only: %i[ edit update ]
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_email_confirmation_path, alert: "Tente novamente mais tarde." }

  def new
  end

  def create
    user = User.find_by(email_address: params[:email_address])
    if user && !user.confirmed?
      EmailConfirmationsMailer.confirm(user).deliver_later
    end

    redirect_to new_session_path, notice: "Se o e-mail estiver aguardando confirmação, você receberá um novo link"
  end

  def edit
  end

  def update
    if @user.confirmed?
      redirect_to new_session_path, notice: "Conta já ativada. Entre com seu e-mail e senha."
    else
      @user.confirm
      start_new_session_for @user
      redirect_to new_account_path, notice: "Conta ativada"
    end
  end

  private
    def set_user_by_token
      @user = User.find_by_token_for!(:email_confirmation, params[:token])
    rescue ActiveSupport::MessageVerifier::InvalidSignature, ActiveRecord::RecordNotFound
      redirect_to new_email_confirmation_path, alert: "Link de confirmação inválido ou expirado"
    end
end
