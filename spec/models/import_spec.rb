require "rails_helper"

RSpec.describe Import, type: :model do
  let(:account) { create(:account) }

  describe "file" do
    it "requires the extension to be .csv or .pdf" do
      import = build(:import, account: account)
      import.file.attach(io: StringIO.new("conteúdo"), filename: "extrato.txt", content_type: "text/plain")

      expect(import).not_to be_valid
      expect(import.errors[:file]).to include("Envie um arquivo .csv ou .pdf")
    end

    it "rejects a file over 5 MB and accepts exactly 5 MB" do
      too_big = build(:import, account: account)
      too_big.file.attach(io: StringIO.new("a" * (5.megabytes + 1)), filename: "extrato.csv", content_type: "text/csv")

      exactly_5mb = build(:import, account: account)
      exactly_5mb.file.attach(io: StringIO.new("a" * 5.megabytes), filename: "extrato.csv", content_type: "text/csv")

      expect(too_big).not_to be_valid
      expect(too_big.errors[:file]).to include("Arquivo maior que 5 MB")
      expect(exactly_5mb).to be_valid
    end

    it "is required" do
      import = Import.new(account: account)

      expect(import).not_to be_valid
      expect(import.errors[:file]).to be_present
    end
  end

  describe "transitions" do
    it "moves pending to processing to completed, recording the counts and the mismatch" do
      import = create(:import, account: account)

      import.start
      expect(import.reload.status).to eq("processing")

      import.complete(imported: 3, skipped: 1, mismatch_cents: 250)
      import.reload
      expect(import.status).to eq("completed")
      expect([ import.imported_count, import.skipped_count, import.total_mismatch_cents ]).to eq([ 3, 1, 250 ])
    end

    it "moves processing to failed, recording the message" do
      import = create(:import, account: account)
      import.start

      import.mark_failed("Arquivo não reconhecido como Conta Nubank")

      expect(import.reload.status).to eq("failed")
      expect(import.error_message).to eq("Arquivo não reconhecido como Conta Nubank")
    end

    it "raises Import::InvalidTransition and leaves the status unchanged when starting a completed import" do
      import = create(:import, account: account)
      import.start
      import.complete(imported: 0, skipped: 0, mismatch_cents: nil)

      expect { import.start }.to raise_error(Import::InvalidTransition)
      expect(import.reload.status).to eq("completed")
    end

    it "raises Import::InvalidTransition and leaves the status unchanged when completing a pending import" do
      import = create(:import, account: account)

      expect { import.complete(imported: 0, skipped: 0, mismatch_cents: nil) }.to raise_error(Import::InvalidTransition)
      expect(import.reload.status).to eq("pending")
    end

    it "raises Import::InvalidTransition and leaves the status unchanged when marking a failed import as failed again" do
      import = create(:import, account: account)
      import.start
      import.mark_failed("Erro inesperado ao processar o arquivo")

      expect { import.mark_failed("outro erro") }.to raise_error(Import::InvalidTransition)
      expect(import.reload.error_message).to eq("Erro inesperado ao processar o arquivo")
    end
  end

  describe "forbidden transitions" do
    forbidden = {
      start: %w[processing completed failed],
      complete: %w[pending completed failed],
      mark_failed: %w[pending completed failed]
    }

    forbidden.each do |transition, statuses|
      statuses.each do |status|
        it "raises Import::InvalidTransition on #{transition} from #{status} and keeps the status" do
          import = create(:import, account: account, status: status)
          call = {
            start: -> { import.start },
            complete: -> { import.complete(imported: 1, skipped: 0, mismatch_cents: nil) },
            mark_failed: -> { import.mark_failed("erro") }
          }.fetch(transition)

          expect(call).to raise_error(Import::InvalidTransition)
          expect(import.reload.status).to eq(status)
        end
      end
    end
  end

  describe ".stale" do
    it "includes pending and processing imports untouched for longer than STALE_AFTER" do
      old = (Import::STALE_AFTER + 1.minute).ago
      stale_pending = create(:import, account:).tap { |import| import.update_columns(updated_at: old) }
      stale_processing = create(:import, account:, status: "processing").tap { |import| import.update_columns(updated_at: old) }
      create(:import, account:, status: "processing")
      create(:import, account:, status: "completed").tap { |import| import.update_columns(updated_at: old) }
      create(:import, account:, status: "failed").tap { |import| import.update_columns(updated_at: old) }

      expect(Import.stale).to contain_exactly(stale_pending, stale_processing)
    end
  end

  describe "#abandon" do
    %w[pending processing].each do |status|
      it "moves #{status} to failed with the abandoned message" do
        import = create(:import, account:, status:)

        import.abandon

        expect(import.reload).to be_failed
        expect(import.error_message).to eq(Import::ABANDONED)
        expect(import).to be_deletable
      end
    end

    %w[completed failed].each do |status|
      it "raises Import::InvalidTransition from #{status} and keeps the status" do
        import = create(:import, account:, status:)

        expect { import.abandon }.to raise_error(Import::InvalidTransition)
        expect(import.reload.status).to eq(status)
      end
    end
  end

  describe "#deletable?" do
    it "is true only for completed and failed imports" do
      pending_import = create(:import, account: account)

      processing_import = create(:import, account: account)
      processing_import.start

      completed_import = create(:import, account: account)
      completed_import.start
      completed_import.complete(imported: 0, skipped: 0, mismatch_cents: nil)

      failed_import = create(:import, account: account)
      failed_import.start
      failed_import.mark_failed("Erro inesperado ao processar o arquivo")

      expect([ pending_import, processing_import, completed_import, failed_import ].map(&:deletable?))
        .to eq([ false, false, true, true ])
    end
  end

  describe "owner" do
    it "requires a user" do
      import = build(:import, account:, user: nil)

      expect(import).not_to be_valid
      expect(import.errors[:user]).to be_present
    end

    it "rejects an account of another user" do
      import = build(:import, account: create(:account), user: account.user)

      expect(import).not_to be_valid
      expect(import.errors[:account_id]).to be_present
    end

    it "stores user_id NOT NULL in the database" do
      import = create(:import, account:)

      expect { import.update_column(:user_id, nil) }.to raise_error(ActiveRecord::NotNullViolation)
    end
  end

  describe "new account name", :ai_model do
    let(:user) { create(:user) }

    it "is required when there is no account, with the message on the field" do
      [ "", "   ", nil ].each do |name|
        import = build(:import, :with_new_account, user:, new_account_name: name)

        expect(import).not_to be_valid
        expect(import.errors[:new_account_name]).to eq([ "não pode ficar em branco" ])
      end
    end

    it "is stored without surrounding spaces and with a null account" do
      import = create(:import, :with_new_account, user:, new_account_name: "  Banco Inter  ")

      expect(import.reload.new_account_name).to eq("Banco Inter")
      expect(import.account_id).to be_nil
      expect(import.user).to eq(user)
    end

    it "is taken when it matches an account of the user, ignoring case and spaces" do
      create(:account, user:, name: "Banco Inter")

      [ "banco inter", " BANCO INTER " ].each do |name|
        import = build(:import, :with_new_account, user:, new_account_name: name)

        expect(import).not_to be_valid
        expect(import.errors[:new_account_name]).to eq([ "Nome já em uso" ])
      end
    end

    it "is free when only an import format of the user has the name, as one kept from a deleted account" do
      create(:import_format, :csv, user:, name: "Cartão C6")

      expect(build(:import, :with_new_account, user:, new_account_name: "cartão c6")).to be_valid
    end

    it "is free when only another user has that account or import format name" do
      other = create(:user)
      create(:account, user: other, name: "Banco Inter")
      create(:import_format, :csv, user: other, name: "Cartão C6")

      expect(build(:import, :with_new_account, user:, new_account_name: "Banco Inter")).to be_valid
      expect(build(:import, :with_new_account, user:, new_account_name: "Cartão C6")).to be_valid
    end

    it "cannot be created without a configured model, with the message on the field", ai_model: nil do
      import = build(:import, :with_new_account, user:)

      expect(import.save).to be(false)
      expect(import.errors[:new_account_name]).to eq([ "Importação com IA indisponível: nenhum modelo configurado" ])
    end

    it "still lets a saved import without account change status after its name is taken or the model is removed" do
      import = create(:import, :with_new_account, user:, new_account_name: "Banco Inter")
      create(:account, user:, name: "Banco Inter")
      import.start
      Rails.configuration.x.import_format_ai.model = nil

      import.mark_failed("Nome já em uso")

      expect(import.reload).to be_failed
    end

    it "is not checked when the import has an account" do
      import = build(:import, account:, new_account_name: account.name)

      expect(import).to be_valid
    end
  end

  describe "#account_name", :ai_model do
    it "is the account name, or the new account name when there is no account" do
      expect(build(:import, account: create(:account, name: "Nubank")).account_name).to eq("Nubank")
      expect(build(:import, :with_new_account, new_account_name: "Banco Inter").account_name).to eq("Banco Inter")
    end
  end

  describe "#status_label", :ai_model do
    it "says the format is being generated while an import without account is processing" do
      with_account = create(:import, account:)
      without_account = create(:import, :with_new_account)
      [ with_account, without_account ].each(&:start)

      expect(without_account.status_label).to eq("Gerando formato com IA")
      expect(with_account.status_label).to eq("Processando")
    end

    it "keeps the usual labels in the other statuses of an import without account" do
      labels = %w[pending completed failed].map { |status| build(:import, :with_new_account, status:).status_label }

      expect(labels).to eq([ "Pendente", "Concluído", "Falhou" ])
    end
  end
end
