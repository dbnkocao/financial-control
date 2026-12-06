class EmailConfirmationsMailer < ApplicationMailer
  def confirm(user)
    @user = user
    @token = user.generate_token_for(:email_confirmation)
    mail subject: "Ative sua conta", to: user.email_address
  end
end
