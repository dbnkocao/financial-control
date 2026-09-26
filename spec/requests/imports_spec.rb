require "rails_helper"

RSpec.describe "Imports", type: :request do
  let(:user) { create(:user) }

  before { sign_in_as user }

  describe "GET /imports/new" do
    it "asks for an account first when the user has none, without the upload form" do
      create(:account)

      get new_import_path

      expect(response).to have_http_status(:ok)
      assert_select "[data-component=empty-state]", text: /Cadastre uma conta antes de importar/ do
        assert_select "a[href=?]", new_account_path
      end
      assert_select "form[action=?]", imports_path, count: 0
      assert_select "input[type=file]", count: 0
    end

    it "shows the upload form with only the user's accounts by name" do
      create(:account, name: "Conta de outra pessoa")
      create(:account, user:, name: "XP", kind: "xp_card")
      create(:account, user:, name: "Nubank", kind: "nubank_checking")

      get new_import_path

      assert_select "form[action=?][enctype=?]", imports_path, "multipart/form-data" do
        assert_select "[data-component=field] select[name=?] option", "import[account_id]" do |options|
          expect(options.map(&:text).reject(&:blank?)).to eq(%w[Nubank XP])
        end
        assert_select "[data-component=field] input[type=file][name=?]", "import[file]"
      end
    end

    it "redirects a visitor without a session to the login page" do
      delete session_path

      get new_import_path

      expect(response).to have_http_status(:found)
      expect(response).to redirect_to(new_session_path)
    end

    it "marks the imports link as the current page" do
      get new_import_path

      assert_select "nav a[aria-current=page]", text: "Importações"
    end
  end

  describe "POST /imports" do
    let(:account) { create(:account, user:) }

    def upload(file, account_id: account.id)
      post imports_path, params: { import: { account_id:, file: }.compact }
    end

    def csv = fixture_file_upload("nubank_checking.csv", "text/csv")

    it "saves a pending import with the file on the user's account, enqueues the job and redirects to it" do
      create(:user)
      owner = create(:user)
      owner_account = create(:account, user: owner)
      create(:user)
      sign_in_as owner

      expect { upload(csv, account_id: owner_account.id) }.to have_enqueued_job(ImportJob).exactly(:once)

      import = Import.sole
      expect([ import.account, import.status ]).to eq([ owner_account, "pending" ])
      expect(import.file.filename.to_s).to eq("nubank_checking.csv")
      expect(import.file.download).to eq(file_fixture("nubank_checking.csv").binread)
      expect(ImportJob).to have_been_enqueued.with(import)
      expect(response).to have_http_status(:found)
      expect(response).to redirect_to(import_path(import))
    end

    it "responds 422 for a file that is not .csv or .pdf" do
      expect { upload(fixture_file_upload("nubank_card.txt", "text/plain")) }.not_to have_enqueued_job(ImportJob)

      expect(Import.count).to eq(0)
      expect(response).to have_http_status(:unprocessable_content)
      assert_select "#file_error", text: "Envie um arquivo .csv ou .pdf"
    end

    it "responds 422 for a file over 5 MB" do
      big = Rack::Test::UploadedFile.new(StringIO.new("a" * (5.megabytes + 1)), "text/csv", original_filename: "grande.csv")

      expect { upload(big) }.not_to have_enqueued_job(ImportJob)

      expect(Import.count).to eq(0)
      expect(response).to have_http_status(:unprocessable_content)
      assert_select "#file_error", text: "Arquivo maior que 5 MB"
    end

    it "responds 422 with an error on the file field when no file is sent" do
      expect { upload(nil) }.not_to have_enqueued_job(ImportJob)

      expect(Import.count).to eq(0)
      expect(response).to have_http_status(:unprocessable_content)
      assert_select "[data-component=field] #file_error", text: "Selecione um arquivo"
      assert_select "select[name=?] option[selected][value=?]", "import[account_id]", account.id.to_s
    end

    it "responds 404 for another user's account" do
      other_account = create(:account)

      expect { upload(csv, account_id: other_account.id) }.not_to have_enqueued_job(ImportJob)

      expect(Import.count).to eq(0)
      expect(response).to have_http_status(:not_found)
    end
  end
end
