class ProfilesController < ApplicationController
  def show
  end

  def destroy
    if Current.user.email_address_matches?(params[:email_address])
      Current.user.destroy!
      cookies.delete(:session_id)
      redirect_to new_session_path, notice: "Seu cadastro e todos os seus dados foram excluídos.", status: :see_other
    else
      @email_confirmation_error = "O e-mail digitado não confere."
      render :show, status: :unprocessable_content
    end
  end
end
