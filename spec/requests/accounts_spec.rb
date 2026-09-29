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

    it "lists only the user's accounts ordered by name with the import format name" do
      xp_format = create(:import_format, :cartao_xp, user: user)
      nubank_format = create(:import_format, :conta_nubank, user: user)
      create(:account, user: user, name: "XP", import_format: xp_format)
      create(:account, user: user, name: "Nubank", import_format: nubank_format)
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

    it "paginates the list at 20 per page" do
      format = create(:import_format, :csv, user: user)
      create_list(:account, 21, user: user, import_format: format)

      get accounts_path
      assert_select "tbody tr", count: 20
      assert_select "nav[aria-label=?]", "Paginação"

      get accounts_path(page: 2)
      assert_select "tbody tr", count: 1
    end

    it "shows no pagination nav when everything fits on one page" do
      create(:account, user: user)

      get accounts_path

      assert_select "nav[aria-label=?]", "Paginação", count: 0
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
      format = create(:import_format, :csv, user: owner)

      expect { create_account(name: "Nubank", import_format_id: format.id) }.to change(Account, :count).by(1)

      account = Account.last
      expect([ account.user, account.name, account.import_format ]).to eq([ owner, "Nubank", format ])
      expect(response).to have_http_status(:found)
      expect(response).to redirect_to(accounts_path)
    end

    it "responds 422 when the user already has an account with that name" do
      create(:account, user: user, name: "Nubank")
      format = create(:import_format, :csv, user: user)

      expect { create_account(name: "nubank", import_format_id: format.id) }.not_to change(Account, :count)

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "#name_error"
    end

    it "responds 422 when the name is blank" do
      format = create(:import_format, :csv, user: user)

      expect { create_account(name: "", import_format_id: format.id) }.not_to change(Account, :count)

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "#name_error"
    end

    it "responds 422 when import_format_id is blank" do
      expect { create_account(name: "Nubank", import_format_id: "") }.not_to change(Account, :count)

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "#import_format_id_error"
    end

    it "responds 404 when import_format_id belongs to another user" do
      other_format = create(:import_format, :csv)

      expect { create_account(name: "Nubank", import_format_id: other_format.id) }.not_to change(Account, :count)

      expect(response).to have_http_status(:not_found)
    end

    it "responds 404 when import_format_id does not exist" do
      expect { create_account(name: "Nubank", import_format_id: 0) }.not_to change(Account, :count)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /accounts/new" do
    it "lists the user's own import formats as options, ordered by name" do
      create(:import_format, :cartao_xp, user: user)
      create(:import_format, :conta_nubank, user: user)
      create(:import_format, :csv, user: create(:user))

      get new_account_path

      assert_select "[data-component=field] select[name=?] option", "account[import_format_id]" do |options|
        expect(options.map(&:text).reject(&:blank?)).to eq([ "Cartão XP", "Conta Nubank" ])
      end
    end
  end

  describe "GET /accounts/:id/edit" do
    it "shows the name field without the import format field" do
      account = create(:account, user: user)

      get edit_account_path(account)

      expect(response).to have_http_status(:ok)
      assert_select "[name=?]", "account[name]"
      assert_select "[name=?]", "account[import_format_id]", count: 0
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

    it "keeps the original import_format when the request sends a different one" do
      original = create(:import_format, :csv, user: user)
      other = create(:import_format, :pdf, user: user)
      account = create(:account, user: user, name: "Nubank", import_format: original)

      patch account_path(account), params: { account: { name: "Nubank PF", import_format_id: other.id } }

      expect(account.reload.import_format).to eq(original)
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
