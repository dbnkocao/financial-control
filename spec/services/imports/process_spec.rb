require "rails_helper"
require "turbo/broadcastable/test_helper"

RSpec.describe Imports::Process do
  let(:user) { create(:user) }
  let(:account) { create(:account, user:, import_format: create(:import_format, :conta_nubank, user:)) }

  def import_with(fixture, account:)
    import = build(:import, account:)
    import.file.attach(io: file_fixture(fixture).open, filename: fixture)
    import.save!
    import
  end

  def result_with(rows: [], printed_total_cents: nil, parsed_total_cents: nil)
    Importers::Result.new(rows:, statement_due_on: nil, printed_total_cents:, parsed_total_cents:)
  end

  def row(description, external_id: nil)
    Importers::Row.new(
      occurred_on: Date.new(2026, 8, 3), description:, amount_cents: -1000,
      reference_month: Date.new(2026, 8, 1), external_id:
    )
  end

  describe "a readable file" do
    it "completes the CSV fixture with one transaction per distinct line, passing through processing" do
      import = import_with("nubank_checking.csv", account:)
      statuses_while_reading = []
      real_importer = Importers::Csv.new(account.import_format)
      importer = ->(path) do
        statuses_while_reading << Import.find(import.id).status
        real_importer.call(path)
      end

      described_class.new(import, importer:).call

      expected_rows = real_importer.call(file_fixture("nubank_checking.csv").to_s).rows.uniq(&:external_id)
      expect(statuses_while_reading).to eq([ "processing" ])
      expect(import.reload).to be_completed
      expect(import.imported_count).to eq(3)
      expect(import.transactions.order(:occurred_on, :external_id)
        .pluck(:account_id, :occurred_on, :description, :amount_cents, :reference_month, :external_id))
        .to eq(expected_rows.sort_by { |r| [ r.occurred_on, r.external_id ] }.map { |r|
          [ account.id, r.occurred_on, r.description, r.amount_cents, r.reference_month, r.external_id ]
        })
      expect(import.transactions.pluck(:created_at, :updated_at).flatten).to all(be_present)
    end

    it "skips an Identificador repeated in the file or already in the account, and imports one only in another account" do
      other_account = create(:account, user:)
      create(:transaction, account:, import: create(:import, account:), external_id: "3f1c2a7e-0b4d-4c1e-9a52-1d0e6b7c8a01")
      create(:transaction, account: other_account, import: create(:import, account: other_account),
             external_id: "c4e6a8b0-2d4f-4a6b-9c8d-3f2a4b5c6d03")
      import = import_with("nubank_checking.csv", account:)

      described_class.new(import).call

      expect(import.reload).to be_completed
      expect(import.imported_count).to eq(2)
      expect(import.skipped_count).to eq(2)
      expect(import.transactions.pluck(:external_id)).to contain_exactly(
        "8b2d4e6f-1a3c-4d5e-8f70-2e1f3a4b5c02", "c4e6a8b0-2d4f-4a6b-9c8d-3f2a4b5c6d03"
      )
      expect(Transaction.where(external_id: "c4e6a8b0-2d4f-4a6b-9c8d-3f2a4b5c6d03").pluck(:account_id))
        .to contain_exactly(account.id, other_account.id)
    end

    it "imports nothing new when the same CSV is imported again into the account" do
      first = import_with("nubank_checking.csv", account:)
      described_class.new(first).call

      second = import_with("nubank_checking.csv", account:)
      described_class.new(second).call

      expect(first.reload).to be_completed
      expect(second.reload).to be_completed
      expect([ second.imported_count, second.skipped_count ]).to eq([ 0, 4 ])
      expect(second.transactions).to be_empty
      expect(account.transactions.count).to eq(3)
    end

    it "completes a CSV with only the header with 0 imported and 0 skipped" do
      import = create(:import, account:)

      described_class.new(import).call

      expect(import.reload).to be_completed
      expect([ import.imported_count, import.skipped_count ]).to eq([ 0, 0 ])
      expect(import.transactions).to be_empty
    end

    it "keeps both identical lines of a statement" do
      card = create(:account, user:, import_format: create(:import_format, :cartao_nubank, user:))
      import = import_with("nubank_card.pdf", account: card)

      described_class.new(import).call

      expect(import.reload).to be_completed
      expect(import.imported_count).to eq(7)
      expect(import.statement_due_on).to eq(Date.new(2026, 1, 9))
      expect(import.transactions.where(description: "Padaria Modelo").pluck(:occurred_on, :amount_cents))
        .to eq([ [ Date.new(2025, 12, 15), -2390 ], [ Date.new(2025, 12, 15), -2390 ] ])
    end

    it "categorizes by the user's rules with source rule, and leaves unmatched lines without category" do
      DefaultCategories.new.create_for(user)
      create(:category_rule, category: create(:category, user: create(:user)), pattern: "Transferência enviada")
      transfer = user.categories.find_by!(name: "Transferência")
      import = import_with("nubank_checking.csv", account:)

      described_class.new(import).call

      expect(import.transactions.find_by!(description: "Pagamento de fatura").attributes)
        .to include("category_id" => transfer.id, "category_source" => "rule")
      expect(import.transactions.where.not(description: "Pagamento de fatura").pluck(:category_id, :category_source))
        .to eq([ [ nil, nil ], [ nil, nil ] ])
    end

    it "records the difference between the printed and the parsed totals" do
      import = create(:import, account:)
      importer = ->(_path) { result_with(rows: [ row("Compra") ], printed_total_cents: 5000, parsed_total_cents: 3766) }

      described_class.new(import, importer:).call

      expect(import.reload).to be_completed
      expect(import.total_mismatch_cents).to eq(1234)
    end

    it "records no difference when the totals match" do
      import = create(:import, account:)
      importer = ->(_path) { result_with(rows: [ row("Compra") ], printed_total_cents: 5000, parsed_total_cents: 5000) }

      described_class.new(import, importer:).call

      expect(import.reload).to be_completed
      expect(import.total_mismatch_cents).to be_nil
    end
  end

  describe "a statement already imported" do
    let(:card) { create(:account, user:, import_format: create(:import_format, :cartao_xp, user:)) }

    it "fails the second import of the same statement without new transactions" do
      described_class.new(import_with("xp_card.pdf", account: card)).call
      second = import_with("xp_card.pdf", account: card)

      expect { described_class.new(second).call }.not_to change(Transaction, :count)

      expect(second.reload).to be_failed
      expect(second.error_message).to eq("Fatura com vencimento em 09/09/2026 já importada")
      expect(second.transactions).to be_empty
    end

    it "accepts the statement again when the previous import failed" do
      create(:import, account: card, status: "failed", statement_due_on: Date.new(2026, 9, 9))
      import = import_with("xp_card.pdf", account: card)

      described_class.new(import).call

      expect(import.reload).to be_completed
      expect(import.imported_count).to eq(8)
    end

    it "accepts the statement again when the previous import was deleted" do
      first = import_with("xp_card.pdf", account: card)
      described_class.new(first).call
      first.destroy!
      import = import_with("xp_card.pdf", account: card)

      described_class.new(import).call

      expect(import.reload).to be_completed
      expect(import.imported_count).to eq(8)
    end

    it "fails the import that loses a race to a concurrent one completed after the check" do
      import = import_with("xp_card.pdf", account: card)
      allow(Transaction).to receive(:insert_all).and_wrap_original do |original, *args, **options|
        create(:import, account: card, status: "completed", statement_due_on: Date.new(2026, 9, 9))
        original.call(*args, **options)
      end
      raised_on_complete = nil
      allow(import).to receive(:complete).and_wrap_original do |original, **options|
        original.call(**options)
      rescue => error
        raised_on_complete = error
        raise
      end

      described_class.new(import).call

      expect(raised_on_complete).to be_a(ActiveRecord::RecordNotUnique)
      expect(raised_on_complete.message).to include("imports.account_id, imports.statement_due_on")
      expect(import.reload).to be_failed
      expect(import.error_message).to eq("Fatura com vencimento em 09/09/2026 já importada")
      expect(Transaction.count).to eq(0)
    end
  end

  describe "status broadcasts" do
    include Turbo::Broadcastable::TestHelper

    def rendered_statuses(broadcasts)
      broadcasts.map { |broadcast| broadcast.to_html[/data-import-status="(\w+)"/, 1] }
    end

    it "replaces the import on its stream when processing starts and when it completes" do
      import = create(:import, account:)

      described_class.new(import).call

      broadcasts = capture_turbo_stream_broadcasts(import)

      expect(broadcasts.map { |b| [ b["action"], b["target"] ] }).to eq([ [ "replace", "import_#{import.id}" ] ] * 2)
      expect(rendered_statuses(broadcasts)).to eq(%w[processing completed])
    end

    it "replaces the import on its stream when it fails" do
      import = create(:import, account:)
      importer = ->(_path) { raise Importers::UnrecognizedFile }

      described_class.new(import, importer:).call

      broadcasts = capture_turbo_stream_broadcasts(import)

      expect(rendered_statuses(broadcasts)).to eq(%w[processing failed])
      expect(broadcasts.last.to_html).to include("Arquivo não reconhecido como Conta Nubank")
    end
  end

  describe "a file that fails" do
    it "fails an XP statement sent to a Nubank card account" do
      card = create(:account, user:, import_format: create(:import_format, :cartao_nubank, user:))
      import = import_with("xp_card.pdf", account: card)

      described_class.new(import).call

      expect(import.reload).to be_failed
      expect(import.error_message).to eq("Arquivo não reconhecido como Cartão Nubank")
      expect(Transaction.count).to eq(0)
    end

    it "fails when a format's pattern times out reading the file" do
      import = create(:import, account:)
      importer = ->(_path) { raise Regexp::TimeoutError, "regexp timeout" }

      described_class.new(import, importer:).call

      expect(import.reload).to be_failed
      expect(import.error_message).to eq("Padrão do formato demorou demais para ler o arquivo")
      expect(Transaction.count).to eq(0)
    end

    it "fails with the line number and the line text cut at 80 characters" do
      import = create(:import, account:)
      text = "10/08/2026,abc,c4e6a8b0-2d4f-4a6b-9c8d-3f2a4b5c6d03,Pagamento de fatura com uma descrição bem longa"
      importer = ->(_path) { raise Importers::UnreadableLine.new(line_number: 4, text:) }

      described_class.new(import, importer:).call

      expect(import.reload).to be_failed
      expect(import.error_message).to eq("Linha 4 não pôde ser lida: #{text[0, 77]}...")
      expect(import.error_message.delete_prefix("Linha 4 não pôde ser lida: ").length).to eq(80)
      expect(Transaction.count).to eq(0)
    end

    it "fails on an unexpected error and logs the import id and the error class" do
      import = create(:import, account:)
      importer = ->(_path) { raise "pdftotext quebrou" }
      allow(Rails.logger).to receive(:error)

      described_class.new(import, importer:).call

      expect(import.reload).to be_failed
      expect(import.error_message).to eq("Erro inesperado ao processar o arquivo")
      expect(Transaction.count).to eq(0)
      expect(Rails.logger).to have_received(:error).with("[Import #{import.id}] RuntimeError: pdftotext quebrou")
    end

    it "rolls back the inserted transactions when completing fails" do
      import = import_with("nubank_checking.csv", account:)
      inserted_before_error = nil
      allow(import).to receive(:complete) do
        inserted_before_error = Transaction.where(import_id: import.id).count
        raise ActiveRecord::StatementInvalid, "conexão perdida"
      end

      described_class.new(import).call

      expect(inserted_before_error).to eq(3)
      expect(import.reload).to be_failed
      expect(import.error_message).to eq("Erro inesperado ao processar o arquivo")
      expect(Transaction.count).to eq(0)
    end
  end

  describe "an import without account", :ai_model do
    include Turbo::Broadcastable::TestHelper

    def new_account_import(fixture, name: "Banco Inter")
      import = create(:import, :with_new_account, user:, new_account_name: name)
      import.file.attach(io: file_fixture(fixture).open, filename: fixture)
      import
    end

    def generated_from(default_name, fixture, name: "Banco Inter")
      import_format = ImportFormat.new(DefaultImportFormats::DEFINITIONS.fetch(default_name).merge(user:, name:))
      result = Importers.for(import_format).call(file_fixture(fixture).to_s)
      ImportFormats::Generation::Generated.new(import_format:, result:)
    end

    def failing(error) = -> { raise error }

    def expect_nothing_created(import)
      expect(ImportFormat.where(user:)).to be_empty
      expect(Account.where(user:)).to be_empty
      expect(Transaction.count).to eq(0)
      expect([ import.account_id, import.statement_due_on ]).to eq([ nil, nil ])
    end

    it "creates the format and the account with the new account name, links the import and inserts the rows with category rules" do
      import = new_account_import("xp_card.pdf")
      generated = generated_from("Cartão XP", "xp_card.pdf")
      category = create(:category, user:)
      create(:category_rule, user:, category:, pattern: "supermercado")

      described_class.new(import, generation: -> { generated }).call

      import_format = ImportFormat.sole
      account = Account.sole
      expect(import_format).to have_attributes(DefaultImportFormats::DEFINITIONS.fetch("Cartão XP").merge(name: "Banco Inter", user_id: user.id))
      expect(account).to have_attributes(name: "Banco Inter", user_id: user.id, import_format_id: import_format.id)
      import.reload
      expect([ import.status, import.account_id, import.statement_due_on ]).to eq([ "completed", account.id, Date.new(2026, 9, 9) ])
      expect([ import.imported_count, import.skipped_count ]).to eq([ 8, 0 ])
      expect(import.transactions.order(:id).pluck(:account_id, :occurred_on, :description, :amount_cents, :reference_month))
        .to eq(generated.result.rows.map { [ account.id, it.occurred_on, it.description, it.amount_cents, it.reference_month ] })
      expect(import.transactions.find_by!(description: "SUPERMERCADO EXEMPLO")).to have_attributes(category_id: category.id, category_source: "rule")
      expect(import.transactions.where.not(description: "SUPERMERCADO EXEMPLO").pluck(:category_id).uniq).to eq([ nil ])
    end

    it "counts the rows repeated in a CSV as skipped, like the account path" do
      import = new_account_import("nubank_checking.csv")

      described_class.new(import, generation: -> { generated_from("Conta Nubank", "nubank_checking.csv") }).call

      expect(import.reload).to be_completed
      expect([ import.imported_count, import.skipped_count ]).to eq([ 3, 1 ])
    end

    it "fails with the generation message and creates nothing" do
      import = new_account_import("nubank_card.pdf")

      described_class.new(import, generation: failing(ImportFormats::Generation::Failed.new("Nenhuma transação encontrada no arquivo"))).call

      import.reload
      expect([ import.status, import.error_message ]).to eq([ "failed", "Nenhuma transação encontrada no arquivo" ])
      expect_nothing_created(import)
    end

    it "completes with the difference between the printed and the parsed totals as a warning" do
      import = new_account_import("nubank_card.pdf")
      import_format = ImportFormat.new(DefaultImportFormats::DEFINITIONS.fetch("Cartão Nubank").merge(user:, name: "Banco Inter", total_excluded_prefix: nil))
      generated = ImportFormats::Generation::Generated.new(import_format:, result: Importers.for(import_format).call(file_fixture("nubank_card.pdf").to_s))

      described_class.new(import, generation: -> { generated }).call

      import.reload
      expect(import).to be_completed
      expect(import.total_mismatch_cents).to eq(36756 - 37015)
    end

    it "creates the account again with the name of a deleted one, naming the new format after the kept one" do
      deleted = create(:account, user:, name: "Banco Inter", import_format: create(:import_format, :csv, user:, name: "Banco Inter"))
      kept_format = deleted.import_format
      deleted.destroy!
      import = new_account_import("nubank_checking.csv")
      reply = RubyLLM::Message.new(role: :assistant, content: DefaultImportFormats::DEFINITIONS.fetch("Conta Nubank").except(:file_type).to_json)
      chat = double(ask: reply)
      allow(chat).to receive_messages(with_instructions: chat, with_schema: chat)

      described_class.new(import, generation: ImportFormats::Generation.new(import, chat:)).call

      import.reload
      expect(import).to be_completed
      expect(import.account).to have_attributes(name: "Banco Inter")
      expect(import.account.import_format.name).to eq("Banco Inter 2")
      expect(ImportFormat.where(user:)).to contain_exactly(kept_format, import.account.import_format)
    end

    it "rolls everything back and fails with Nome já em uso when an account took the name after the upload" do
      import = new_account_import("xp_card.pdf")
      generated = generated_from("Cartão XP", "xp_card.pdf")
      taken = create(:account, user:, name: "banco inter")

      described_class.new(import, generation: -> { generated }).call

      import.reload
      expect([ import.status, import.error_message, import.account_id, import.statement_due_on ]).to eq([ "failed", "Nome já em uso", nil, nil ])
      expect(Account.where(user:)).to contain_exactly(taken)
      expect(ImportFormat.where(user:)).to contain_exactly(taken.import_format)
      expect(Transaction.count).to eq(0)
    end

    it "rolls everything back and fails with Nome já em uso when an import format took the name after the upload" do
      import = new_account_import("xp_card.pdf")
      generated = generated_from("Cartão XP", "xp_card.pdf")
      taken = create(:import_format, :csv, user:, name: "Banco Inter")

      described_class.new(import, generation: -> { generated }).call

      import.reload
      expect([ import.status, import.error_message, import.account_id ]).to eq([ "failed", "Nome já em uso", nil ])
      expect(ImportFormat.where(user:)).to contain_exactly(taken)
      expect(Account.where(user:)).to be_empty
    end

    it "fails with Nome já em uso when the database unique index catches the name" do
      import = new_account_import("xp_card.pdf")
      generated = generated_from("Cartão XP", "xp_card.pdf")
      allow(generated.import_format).to receive(:save!).and_raise(ActiveRecord::RecordNotUnique)

      described_class.new(import, generation: -> { generated }).call

      import.reload
      expect([ import.status, import.error_message ]).to eq([ "failed", "Nome já em uso" ])
      expect_nothing_created(import)
    end

    it "rolls everything back and fails with the unexpected error message when saving breaks" do
      import = new_account_import("xp_card.pdf")
      generated = generated_from("Cartão XP", "xp_card.pdf")
      allow(Transaction).to receive(:insert_all).and_raise(ActiveRecord::StatementInvalid, "boom")

      described_class.new(import, generation: -> { generated }).call

      import.reload
      expect([ import.status, import.error_message ]).to eq([ "failed", "Erro inesperado ao processar o arquivo" ])
      expect_nothing_created(import)
    end

    it "fails with the unexpected error message when the generation breaks unexpectedly" do
      import = new_account_import("xp_card.pdf")

      described_class.new(import, generation: failing(RubyLLM::ServerError.new("boom"))).call

      import.reload
      expect([ import.status, import.error_message ]).to eq([ "failed", "Erro inesperado ao processar o arquivo" ])
      expect_nothing_created(import)
    end

    it "does not call the generation for an import with account" do
      import = import_with("nubank_checking.csv", account:)

      described_class.new(import, generation: failing(RuntimeError.new("generation must not run"))).call

      expect(import.reload).to be_completed
      expect(ImportFormat.where(user:).count).to eq(1)
    end

    it "broadcasts the generating status when it starts and the final status when it ends" do
      import = new_account_import("xp_card.pdf")

      described_class.new(import, generation: -> { generated_from("Cartão XP", "xp_card.pdf") }).call

      broadcasts = capture_turbo_stream_broadcasts(import)
      expect(broadcasts.map { |b| [ b["action"], b["target"] ] }).to eq([ [ "replace", "import_#{import.id}" ] ] * 2)
      expect(broadcasts.first.to_html).to include("Gerando formato com IA")
      expect(broadcasts.last.to_html).to include('data-import-status="completed"')
    end

    it "uses ImportFormats::Generation for the import by default" do
      import = new_account_import("xp_card.pdf")
      generation = instance_double(ImportFormats::Generation, call: generated_from("Cartão XP", "xp_card.pdf"))
      allow(ImportFormats::Generation).to receive(:new).with(import).and_return(generation)

      described_class.new(import).call

      expect(import.reload).to be_completed
      expect(import.account.name).to eq("Banco Inter")
    end
  end

  describe "owner notification" do
    include ActiveJob::TestHelper

    it "enqueues the owner notification when the import completes" do
      import = import_with("nubank_checking.csv", account:)

      described_class.new(import).call

      expect(import.reload).to be_completed
      expect(ImportNotificationJob).to have_been_enqueued.with(import).exactly(:once)
    end

    it "enqueues the owner notification when the file is not recognized" do
      import = import_with("nubank_checking.csv", account:)

      described_class.new(import, importer: ->(_path) { raise Importers::UnrecognizedFile }).call

      expect(import.reload).to be_failed
      expect(ImportNotificationJob).to have_been_enqueued.with(import).exactly(:once)
    end

    it "enqueues the owner notification when the AI generation fails", :ai_model do
      import = create(:import, :with_new_account, user:, new_account_name: "Banco Inter")

      described_class.new(import, generation: -> { raise ImportFormats::Generation::Failed, "Total diverge" }).call

      expect(import.reload).to be_failed
      expect(ImportNotificationJob).to have_been_enqueued.with(import).exactly(:once)
    end

    it "does not enqueue the notification while the file is being read" do
      import = import_with("nubank_checking.csv", account:)
      enqueued_while_reading = nil
      real_importer = Importers::Csv.new(account.import_format)
      importer = ->(path) do
        enqueued_while_reading = enqueued_jobs.any? { |job| job["job_class"] == "ImportNotificationJob" }
        real_importer.call(path)
      end

      described_class.new(import, importer:).call

      expect(enqueued_while_reading).to be(false)
      expect(ImportNotificationJob).to have_been_enqueued.with(import).exactly(:once)
    end
  end
end
