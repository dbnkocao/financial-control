require "rails_helper"

RSpec.describe "Accounts", type: :request do
  let(:user) { create(:user) }

  before { sign_in_as user }

  describe "GET /accounts" do
    it "shows an empty list with the new account button" do
      get accounts_path

      expect(response).to have_http_status(:ok)
      assert_select "a[href=?]", new_account_path, text: "Nova conta"
      assert_select "tbody tr", count: 0
    end

    it "lists only the user's accounts ordered by name with the kind label" do
      create(:account, user: user, name: "XP", kind: "xp_card")
      create(:account, user: user, name: "Nubank", kind: "nubank_checking")
      create(:account, name: "Conta de outra pessoa")

      get accounts_path

      rows = css_select("tbody tr").map { |row| row.css("td").first(2).map { |cell| cell.text.strip } }
      expect(rows).to eq([ [ "Nubank", "Conta Nubank" ], [ "XP", "Cartão XP" ] ])
    end

    it "redirects a visitor without a session to the login page" do
      delete session_path

      get accounts_path

      expect(response).to have_http_status(:found)
      expect(response).to redirect_to(new_session_path)
    end
  end

  describe "POST /accounts" do
    def create_account(params)
      post accounts_path, params: { account: params }
    end

    it "creates the account for the signed-in user and redirects to the list" do
      owner = create(:user)
      create(:user)
      sign_in_as owner

      expect { create_account(name: "Nubank", kind: "nubank_card") }.to change(Account, :count).by(1)

      account = Account.last
      expect([ account.user, account.name, account.kind ]).to eq([ owner, "Nubank", "nubank_card" ])
      expect(response).to have_http_status(:found)
      expect(response).to redirect_to(accounts_path)
    end

    it "responds 422 when the user already has an account with that name" do
      create(:account, user: user, name: "Nubank")

      expect { create_account(name: "nubank", kind: "nubank_card") }.not_to change(Account, :count)

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "#name_error"
    end

    it "responds 422 when the name is blank" do
      expect { create_account(name: "", kind: "nubank_card") }.not_to change(Account, :count)

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "#name_error"
    end

    it "responds 422 when the kind is not a supported source" do
      expect { create_account(name: "Itaú", kind: "itau") }.not_to change(Account, :count)

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "#kind_error"
    end
  end

  describe "GET /accounts/:id/edit" do
    it "shows the name field without the kind field" do
      account = create(:account, user: user)

      get edit_account_path(account)

      expect(response).to have_http_status(:ok)
      assert_select "[name=?]", "account[name]"
      assert_select "[name=?]", "account[kind]", count: 0
    end

    it "responds 404 for another user's account" do
      account = create(:account)

      get edit_account_path(account)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "PATCH /accounts/:id" do
    it "renames the account and redirects to the list" do
      account = create(:account, user: user, name: "Nubank")

      patch account_path(account), params: { account: { name: "Nubank PF" } }

      expect(account.reload.name).to eq("Nubank PF")
      expect(response).to have_http_status(:found)
      expect(response).to redirect_to(accounts_path)
    end

    it "keeps the original kind when the request sends one" do
      account = create(:account, user: user, name: "Nubank", kind: "nubank_checking")

      patch account_path(account), params: { account: { name: "Nubank PF", kind: "xp_card" } }

      expect(account.reload.kind).to eq("nubank_checking")
      expect(response).to redirect_to(accounts_path)
    end

    it "responds 422 when the name is blank" do
      account = create(:account, user: user, name: "Nubank")

      patch account_path(account), params: { account: { name: "" } }

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "#name_error"
      expect(account.reload.name).to eq("Nubank")
    end

    it "responds 404 for another user's account without changing it" do
      account = create(:account, name: "Nubank")

      patch account_path(account), params: { account: { name: "Invadida" } }

      expect(response).to have_http_status(:not_found)
      expect(account.reload.name).to eq("Nubank")
    end
  end

  describe "DELETE /accounts/:id" do
    it "deletes the account and redirects to the list" do
      account = create(:account, user: user)

      expect { delete account_path(account) }.to change(Account, :count).by(-1)

      expect(Account.exists?(account.id)).to be(false)
      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(accounts_path)
    end

    it "asks for confirmation from the list before deleting" do
      account = create(:account, user: user, name: "Nubank")

      get accounts_path

      assert_select "form[action=?][data-turbo-confirm=?]", account_path(account),
        "Apagar a conta Nubank e todas as transações dela?"
    end

    it "responds 404 for another user's account without deleting it" do
      account = create(:account)

      expect { delete account_path(account) }.not_to change(Account, :count)

      expect(response).to have_http_status(:not_found)
    end
  end
end
