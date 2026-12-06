class SessionsController < ApplicationController
  allow_unauthenticated_access only: %i[ new create ]
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_session_path, alert: "Tente novamente mais tarde." }

  def new
  end

  def create
    user = User.authenticate_by(params.permit(:email_address, :password))

    if user&.confirmed?
      start_new_session_for user
      redirect_to after_authentication_url
    elsif user
      flash.now[:alert] = "Confirme seu e-mail para entrar. Não recebeu o link? Peça um novo abaixo."
      render :new, status: :unprocessable_content
    else
      flash.now[:alert] = "E-mail ou senha inválidos"
      render :new, status: :unprocessable_content
    end
  end

  def destroy
    terminate_session
    redirect_to new_session_path, status: :see_other
  end
end
