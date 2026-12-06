class RegistrationsController < ApplicationController
  allow_unauthenticated_access

  def new
    @user = User.new
  end

  def create
    @user = User.new(user_params)

    if UserRegistration.new(@user).save
      redirect_to new_session_path, notice: "Enviamos um link para #{@user.email_address}. Confirme o e-mail para ativar sua conta."
    else
      render :new, status: :unprocessable_content
    end
  end

  private
    def user_params
      params.expect(user: [ :email_address, :password, :password_confirmation ])
    end
end
