require "rails_helper"
require "turbo/broadcastable/test_helper"

RSpec.describe "Imports", type: :request do
  include ActiveJob::TestHelper
  include Turbo::Broadcastable::TestHelper

  let(:user) { create(:user) }

  before { sign_in_as user }

  describe "GET /imports" do
    it "lists only the user's imports, newest first, with account, sent date, status and counts" do
      nubank = create(:account, user:, name: "Nubank")
      xp = create(:account, user:, name: "XP")
      create(:import, account: create(:account, name: "Conta de outra pessoa"))
      travel_to Time.zone.local(2026, 9, 1, 8, 5) do
        create(:import, account: nubank, status: "completed", imported_count: 3, skipped_count: 1)
      end
      travel_to Time.zone.local(2026, 9, 20, 21, 30) do
        create(:import, account: xp, status: "failed")
      end
      create(:import, account: create(:account, name: "Outra conta de outra pessoa"))

      get imports_path

      expect(response).to have_http_status(:ok)
      rows = css_select("tbody tr").map { |row| row.css("td").first(5).map { |cell| cell.text.strip } }
      expect(rows).to eq([
        [ "XP", "20/09/2026 21:30", "Falhou", "0", "0" ],
        [ "Nubank", "01/09/2026 08:05", "Concluído", "3", "1" ]
      ])
      assert_select "thead th", text: "Conta"
      assert_select "a[href=?]", new_import_path, text: "Importar arquivo"
      assert_select "nav a[href=?][aria-current=page]", imports_path, text: "Importações"
    end

    it "subscribes to the user's imports stream so the rows update while processing" do
      import = create(:import, account: create(:account, user:))

      get imports_path

      assert_select "turbo-cable-stream-source[channel=?][signed-stream-name=?]",
        "Turbo::StreamsChannel", Turbo::StreamsChannel.signed_stream_name([ user, :imports ])
      assert_select "tbody tr#row_import_#{import.id}"
    end

    it "shows the empty state with the import button when there are no imports" do
      create(:import)

      get imports_path

      assert_select "tbody tr", count: 0
      assert_select "[data-component=empty-state]" do
        assert_select "a[href=?]", new_import_path, text: "Importar arquivo"
      end
    end
  end

  describe "DELETE /imports/:id" do
    let(:account) { create(:account, user:) }

    it "updates the bell of the user's other tabs without the deleted import's notification" do
      import = create(:import, account:, status: "completed")
      create(:notification, import:)
      kept = create(:notification, import: create(:import, account:, status: "failed"))

      delete import_path(import)

      broadcasts = capture_turbo_stream_broadcasts([ user, :notifications ])
      expect(broadcasts.map { |b| [ b["action"], b["target"] ] })
        .to eq([ [ "update", "notification_count" ], [ "update", "notification_list" ] ])
      expect(broadcasts.first.to_html[/data-notification-count="(\d+)"/, 1]).to eq("1")
      expect(broadcasts.last.css("li").map { |li| li["id"] }).to eq([ ActionView::RecordIdentifier.dom_id(kept) ])
    end

    it "deletes a finished import with its file and transactions and redirects 303 to the list" do
      %w[completed failed].each do |status|
        import = create(:import, account:, status:)
        create_list(:transaction, 2, import:)
        kept = create(:transaction, import: create(:import, account:, status: "completed"))
        blob = import.file.blob

        perform_enqueued_jobs { delete import_path(import) }

        expect(response).to have_http_status(:see_other)
        expect(response).to redirect_to(imports_path)
        expect(Import.exists?(import.id)).to be(false)
        expect(Transaction.where(import_id: import.id)).to be_empty
        expect(Transaction.exists?(kept.id)).to be(true)
        expect(ActiveStorage::Attachment.where(record_type: "Import", record_id: import.id)).to be_empty
        expect(ActiveStorage::Blob.exists?(blob.id)).to be(false)
        expect(ActiveStorage::Blob.service.exist?(blob.key)).to be(false)
      end
    end

    it "keeps a pending or processing import and asks to wait" do
      %w[pending processing].each do |status|
        import = create(:import, account:, status:)
        create(:transaction, import:)

        expect { delete import_path(import) }.to not_change(Import, :count).and not_change(Transaction, :count)

        expect(response).to have_http_status(:see_other)
        expect(response).to redirect_to(import_path(import))
        expect(flash[:alert]).to eq("Aguarde o processamento terminar")
        expect(import.reload.file).to be_attached
      end
    end

    it "responds 404 for another user's import" do
      create(:user)
      import = create(:import)
      create(:user)

      expect { delete import_path(import) }.not_to change(Import, :count)

      expect(response).to have_http_status(:not_found)
    end
  end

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
      create(:account, user:, name: "XP")
      create(:account, user:, name: "Nubank")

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

  describe "GET /imports/:id" do
    let(:account) { create(:account, user:) }

    it "subscribes to the import stream and renders the import element" do
      import = create(:import, account:)

      get import_path(import)

      expect(response).to have_http_status(:ok)
      assert_select "turbo-cable-stream-source[channel=?][signed-stream-name=?]",
        "Turbo::StreamsChannel", Turbo::StreamsChannel.signed_stream_name(import)
      assert_select "#import_#{import.id}"
    end

    it "shows a completed import with its counts" do
      import = create(:import, account:, status: "completed", imported_count: 3, skipped_count: 1)

      get import_path(import)

      assert_select "#import_#{import.id}" do
        assert_select "[data-import-status=completed]", text: "Concluído"
        assert_select "p", text: "3 importadas, 1 já existentes"
      end
    end

    it "shows a failed import with its error message and without counts" do
      import = create(:import, account:, status: "failed", error_message: "Arquivo não reconhecido como Conta Nubank")

      get import_path(import)

      assert_select "#import_#{import.id}" do
        assert_select "[data-import-status=failed]", text: "Falhou"
        assert_select "p", text: "Arquivo não reconhecido como Conta Nubank"
      end
      expect(response.body).not_to include("importadas")
    end

    it "shows pending and processing imports by their label, without counts" do
      { "pending" => "Pendente", "processing" => "Processando" }.each do |status, label|
        import = create(:import, account:, status:)

        get import_path(import)

        assert_select "[data-import-status=?]", status, text: label
        expect(response.body).not_to include("importadas")
      end
    end

    it "warns about the difference between the statement total and the imported lines" do
      import = create(:import, account:, status: "completed", total_mismatch_cents: 1234)

      get import_path(import)

      assert_select "#import_#{import.id} p", text: "Diferença de R$ 12,34 entre o total da fatura e as linhas importadas"
    end

    it "shows no difference warning when the totals match" do
      import = create(:import, account:, status: "completed", total_mismatch_cents: nil)

      get import_path(import)

      expect(response.body).not_to include("Diferença de")
    end

    it "responds 404 for another user's import" do
      create(:user)
      import = create(:import)
      create(:user)

      get import_path(import)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "POST /imports" do
    let(:account) { create(:account, user:) }

    def upload(file, account_id: account.id)
      post imports_path, params: { import: { account_id:, file: }.compact }
    end

    def csv = fixture_file_upload("nubank_checking.csv", "text/csv")

    it "saves a pending import with the file on the user's account, enqueues the job and redirects to the list" do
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
      expect(response).to redirect_to(imports_path)
    end

    it "announces the background processing on the list after a valid upload" do
      upload(csv)

      expect(flash[:notice]).to eq("Importação recebida. Ela será processada em segundo plano.")
      follow_redirect!
      assert_select "p[role=status]", text: "Importação recebida. Ela será processada em segundo plano."
    end

    it "does not show the background processing notice when the upload is invalid" do
      upload(fixture_file_upload("nubank_card.txt", "text/plain"))

      expect(response).to have_http_status(:unprocessable_content)
      expect(flash[:notice]).to be_nil
      assert_select "p[role=status]", text: "Importação recebida. Ela será processada em segundo plano.", count: 0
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

  describe "Nova conta com IA" do
    def csv = fixture_file_upload("nubank_checking.csv", "text/csv")

    def upload_new_account(name, file: csv)
      post imports_path, params: { import: { new_account_name: name, file: }.compact }
    end

    describe "GET /imports/new" do
      it "hides the AI option and the account name field without a configured model" do
        create(:account, user:)

        get new_import_path

        assert_select "select[name=source]", count: 0
        assert_select "option", text: "Nova conta com IA", count: 0
        assert_select "input[name=?]", "import[new_account_name]", count: 0
        assert_select "select[name=?]", "import[account_id]"
      end

      it "offers the source choice, with the account name field in the AI group, when a model is configured", :ai_model do
        create(:account, user:, name: "Nubank")

        get new_import_path

        assert_select "form[data-controller=visibility]" do
          assert_select "label", text: "Origem"
          assert_select "select[name=source][data-visibility-target=select] option" do |options|
            expect(options.map { [ it.text, it["value"] ] }).to eq([ [ "Conta existente", "existing" ], [ "Nova conta com IA", "ai" ] ])
          end
          assert_select "[data-visibility-show-value=existing] select[name=?]", "import[account_id]"
          assert_select "[data-visibility-show-value=ai]" do
            assert_select "label", text: "Nome da conta"
            assert_select "input[type=text][name=?]", "import[new_account_name]"
          end
        end
      end

      it "shows the form with only the AI fields instead of the empty state when the user has no account", :ai_model do
        create(:account)

        get new_import_path

        expect(response).to have_http_status(:ok)
        assert_select "[data-component=empty-state]", count: 0
        assert_select "form[action=?]", imports_path do
          assert_select "select[name=source]", count: 0
          assert_select "select[name=?]", "import[account_id]", count: 0
          assert_select "input[type=text][name=?]", "import[new_account_name]"
          assert_select "input[type=file][name=?]", "import[file]"
        end
      end
    end

    describe "POST /imports" do
      it "refuses with 422 and an error on the field when no model is configured" do
        expect { upload_new_account("Banco Inter") }.not_to have_enqueued_job(ImportJob)

        expect(Import.count).to eq(0)
        expect(response).to have_http_status(:unprocessable_content)
        assert_select "#new_account_name_error", text: "Importação com IA indisponível: nenhum modelo configurado"
      end

      context "with a configured model", :ai_model do
        it "saves a pending import of the session user without account, enqueues the job and redirects 302 to the list" do
          create(:user)
          owner = create(:user)
          create(:user)
          sign_in_as owner

          expect { upload_new_account("  Banco Inter  ") }.to have_enqueued_job(ImportJob).exactly(:once)

          import = Import.sole
          expect([ import.user, import.account, import.status, import.new_account_name ]).to eq([ owner, nil, "pending", "Banco Inter" ])
          expect(import.file.filename.to_s).to eq("nubank_checking.csv")
          expect(ImportJob).to have_been_enqueued.with(import)
          expect(response).to have_http_status(:found)
          expect(response).to redirect_to(imports_path)
        end

        it "responds 422 with the blank error on the field when the name is blank" do
          create(:account, user:)

          [ "", "   " ].each do |name|
            expect { upload_new_account(name) }.not_to have_enqueued_job(ImportJob)

            expect(Import.count).to eq(0)
            expect(response).to have_http_status(:unprocessable_content)
            assert_select "#new_account_name_error", text: "não pode ficar em branco"
            assert_select "select[name=source] option[selected][value=ai]"
          end
        end

        it "responds 422 with Nome já em uso when an account of the user has the name" do
          create(:account, user:, name: "Banco Inter")

          expect { upload_new_account(" BANCO INTER ") }.not_to have_enqueued_job(ImportJob)

          expect(Import.count).to eq(0)
          expect(response).to have_http_status(:unprocessable_content)
          assert_select "#new_account_name_error", text: "Nome já em uso"
        end

        it "accepts a name that only an import format of the user has, as one kept from a deleted account" do
          create(:import_format, :csv, user:, name: "Cartão C6")

          expect { upload_new_account("cartão c6") }.to have_enqueued_job(ImportJob)
        end

        it "responds 422 with today's file errors" do
          big = Rack::Test::UploadedFile.new(StringIO.new("a" * (5.megabytes + 1)), "text/csv", original_filename: "grande.csv")

          { fixture_file_upload("nubank_card.txt", "text/plain") => "Envie um arquivo .csv ou .pdf", big => "Arquivo maior que 5 MB" }.each do |file, message|
            expect { upload_new_account("Banco Inter", file:) }.not_to have_enqueued_job(ImportJob)

            expect(Import.count).to eq(0)
            expect(response).to have_http_status(:unprocessable_content)
            assert_select "#file_error", text: message
          end
        end

        it "keeps the account path: saves the import on the user's account with the session user as owner" do
          account = create(:account, user:)

          post imports_path, params: { import: { account_id: account.id, file: csv } }

          import = Import.sole
          expect([ import.user, import.account, import.new_account_name ]).to eq([ user, account, nil ])
          expect(response).to redirect_to(imports_path)
        end

        it "responds 404 for another user's account" do
          post imports_path, params: { import: { account_id: create(:account).id, file: csv } }

          expect(Import.count).to eq(0)
          expect(response).to have_http_status(:not_found)
        end
      end
    end

    describe "imports without account", :ai_model do
      it "lists them with the new account name, next to the user's imports with account, and none of another user" do
        create(:import, :with_new_account, new_account_name: "Banco de outra pessoa")
        travel_to(Time.zone.local(2026, 11, 1, 9, 0)) { create(:import, account: create(:account, user:, name: "Nubank")) }
        travel_to(Time.zone.local(2026, 11, 2, 9, 0)) { create(:import, :with_new_account, user:, new_account_name: "Banco Inter", status: "failed") }

        get imports_path

        rows = css_select("tbody tr").map { |row| row.css("td").first(3).map { |cell| cell.text.strip } }
        expect(rows).to eq([
          [ "Banco Inter", "02/11/2026 09:00", "Falhou" ],
          [ "Nubank", "01/11/2026 09:00", "Pendente" ]
        ])
      end

      it "shows one with 200 and its status" do
        import = create(:import, :with_new_account, user:)
        import.start

        get import_path(import)

        expect(response).to have_http_status(:ok)
        assert_select "[data-import-status=processing]", text: "Gerando formato com IA"
      end

      it "deletes a failed one and redirects 303 to the list" do
        import = create(:import, :with_new_account, user:, status: "failed")

        delete import_path(import)

        expect(Import.exists?(import.id)).to be(false)
        expect(response).to have_http_status(:see_other)
        expect(response).to redirect_to(imports_path)
        expect(flash[:notice]).to eq("Importação apagada")
      end

      it "responds 404 to show or delete another user's one" do
        import = create(:import, :with_new_account, status: "failed")

        get import_path(import)
        expect(response).to have_http_status(:not_found)

        expect { delete import_path(import) }.not_to change(Import, :count)
        expect(response).to have_http_status(:not_found)
      end
    end
  end
end
