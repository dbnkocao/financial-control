class Imports::Process
  def initialize(import, importer: Importers.for(import.account.kind), matcher: CategoryMatcher.for(import.account.user))
    @import = import
    @importer = importer
    @matcher = matcher
  end

  def call
    import.start
    broadcast
    process
    broadcast
  end

  private
    attr_reader :import, :importer, :matcher

    def process
      result = import.file.open { |file| importer.call(file.path) }
      import.update!(statement_due_on: result.statement_due_on)
      persist(result)
    rescue Importers::UnrecognizedFile
      import.mark_failed("Arquivo não reconhecido como #{import.account.kind_label}")
    rescue Importers::UnreadableLine => error
      import.mark_failed("Linha #{error.line_number} não pôde ser lida: #{error.text.truncate(80)}")
    rescue StandardError => error
      Rails.logger.error("[Import #{import.id}] #{error.class}: #{error.message}")
      import.mark_failed("Erro inesperado ao processar o arquivo")
    end

    def persist(result)
      ActiveRecord::Base.transaction do
        if statement_already_imported?
          import.mark_failed(statement_already_imported_message)
        else
          rows = result.rows.map { |row| attributes_for(row) }
          inserted = Transaction.insert_all(rows, unique_by: %i[account_id external_id], returning: %w[id])

          import.complete(imported: inserted.length, skipped: rows.size - inserted.length, mismatch_cents: result.mismatch_cents)
        end
      end
    rescue ActiveRecord::RecordNotUnique
      import.reload.mark_failed(statement_already_imported_message)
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
