class Imports::Process
  NAME_TAKEN = "Nome já em uso".freeze
  UNEXPECTED_ERROR = "Erro inesperado ao processar o arquivo".freeze

  def initialize(import, importer: nil, matcher: nil, generation: nil, notification: nil)
    @import = import
    @importer = importer
    @matcher = matcher
    @generation = generation
    @notification = notification
  end

  def call
    import.start
    broadcast

    if import.account
      process
    else
      process_new_account
    end

    broadcast
    notification.call if import.deletable?
  end

  private
    attr_reader :import

    def importer = @importer ||= Importers.for(import.account.import_format)
    def matcher = @matcher ||= CategoryMatcher.for(import.user)
    def generation = @generation ||= ImportFormats::Generation.new(import)
    def notification = @notification ||= ImportNotification.new(import)

    def process
      result = import.file.open { |file| importer.call(file.path) }
      import.update!(statement_due_on: result.statement_due_on)
      persist(result)
    rescue Importers::UnrecognizedFile, Importers::UnreadableLine, Regexp::TimeoutError => error
      import.mark_failed(Importers::FailureMessage.for(error, format_name: import.account.import_format.name))
    rescue StandardError => error
      Rails.logger.error("[Import #{import.id}] #{error.class}: #{error.message}")
      import.mark_failed(UNEXPECTED_ERROR)
    end

    def process_new_account
      persist_new_account(generation.call)
    rescue ImportFormats::Generation::Failed => error
      import.mark_failed(error.message)
    rescue StandardError => error
      Rails.logger.error("[Import #{import.id}] #{error.class}: #{error.message}")
      import.reload.mark_failed(UNEXPECTED_ERROR)
    end

    def persist_new_account(generated)
      ActiveRecord::Base.transaction do
        generated.import_format.save!
        account = import.user.accounts.create!(name: import.new_account_name, import_format: generated.import_format)
        import.update!(account:, statement_due_on: generated.result.statement_due_on)
        insert(generated.result)
      end
    rescue ActiveRecord::RecordInvalid => error
      if error.record.errors.of_kind?(:name, :taken)
        import.reload.mark_failed(NAME_TAKEN)
      else
        raise
      end
    rescue ActiveRecord::RecordNotUnique
      import.reload.mark_failed(NAME_TAKEN)
    end

    def persist(result)
      ActiveRecord::Base.transaction do
        if statement_already_imported?
          import.mark_failed(statement_already_imported_message)
        else
          insert(result)
        end
      end
    rescue ActiveRecord::RecordNotUnique
      import.reload.mark_failed(statement_already_imported_message)
    end

    def insert(result)
      rows = result.rows.map { |row| attributes_for(row) }
      inserted = Transaction.insert_all(rows, unique_by: %i[account_id external_id], returning: %w[id])

      import.complete(imported: inserted.length, skipped: rows.size - inserted.length, mismatch_cents: result.mismatch_cents)
    end

    def statement_already_imported?
      import.statement_due_on.present? &&
        import.account.imports.completed.exists?(statement_due_on: import.statement_due_on)
    end

    def statement_already_imported_message
      "Fatura com vencimento em #{import.statement_due_on.strftime("%d/%m/%Y")} já importada"
    end

    def attributes_for(row)
      category_id = matcher.category_id_for(row.description)

      {
        account_id: import.account_id,
        import_id: import.id,
        occurred_on: row.occurred_on,
        reference_month: row.reference_month,
        description: row.description,
        amount_cents: row.amount_cents,
        external_id: row.external_id,
        category_id: category_id,
        category_source: category_id && "rule"
      }
    end

    def broadcast
      Turbo::StreamsChannel.broadcast_replace_to(
        import,
        target: ActionView::RecordIdentifier.dom_id(import),
        partial: "imports/import",
        locals: { import: import }
      )
    end
end
