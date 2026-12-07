require "rails_helper"

RSpec.describe "Profiles", type: :request do
  let(:user) { create(:user, email_address: "fulano@example.com") }

  describe "GET /profile" do
    it "redirects a visitor without a session to the login page" do
      get profile_path

      expect(response).to redirect_to(new_session_path)
    end

    it "shows the user's email and the deletion form" do
      sign_in_as user

      get profile_path

      expect(response).to have_http_status(:ok)
      assert_select "strong", text: "fulano@example.com"
      assert_select "form[action=?] input[name=_method][value=delete]", profile_path
      assert_select "input[type=submit][value=?]", "Excluir meu cadastro"
    end
  end

  describe "DELETE /profile" do
    before { sign_in_as user }

    it "deletes the user with all their data, ends the session and redirects to the login page" do
      import = create(:import, account: create(:account, user: user))
      category = create(:category, user: user)
      create(:category, user: user, parent: category)
      create(:transaction, import: import, category: category)
      create(:category_rule, category: category)
      create(:notification, import: import)
      other_import = create(:import)

      expect { delete profile_path, params: { email_address: " Fulano@Example.com " } }
        .to change(User, :count).by(-1)

      expect(response).to redirect_to(new_session_path)
      expect(flash[:notice]).to eq("Seu cadastro e todos os seus dados foram excluídos.")
      expect(cookies[:session_id]).to be_blank
      expect(User.exists?(user.id)).to be(false)
      [ Account, Import, Category, CategoryRule, ImportFormat, Notification, Session, EmailConfirmation ].each do |model|
        expect(model.where(user_id: user.id)).not_to exist
      end
      expect(Transaction.where(import: import)).not_to exist
      expect(Import.where(id: other_import.id)).to exist
    end

    it "no longer authenticates after the deletion" do
      delete profile_path, params: { email_address: "fulano@example.com" }

      get accounts_path

      expect(response).to redirect_to(new_session_path)
    end

    it "keeps the user and shows an error when the email does not match" do
      expect { delete profile_path, params: { email_address: "outro@example.com" } }
        .not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "#email_address_error", text: "O e-mail digitado não confere."
    end

    it "keeps the user when the email is blank" do
      expect { delete profile_path }.not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_content)
    end
  end
end
