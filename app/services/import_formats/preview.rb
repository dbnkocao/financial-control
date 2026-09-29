class ImportFormats::Preview
  Result = Data.define(:rows, :statement_due_on, :printed_total_cents, :parsed_total_cents, :mismatch_cents, :error)

  def initialize(import_format, importer: Importers.for(import_format))
    @import_format = import_format
    @importer = importer
  end

  def call(uploaded_file)
    error = validation_error(uploaded_file)
    return failure(error) if error

    result = importer.call(uploaded_file.path)

    Result.new(
      rows: result.rows, statement_due_on: result.statement_due_on,
      printed_total_cents: result.printed_total_cents, parsed_total_cents: result.parsed_total_cents,
      mismatch_cents: result.mismatch_cents, error: nil
    )
  rescue Importers::UnrecognizedFile, Importers::UnreadableLine, Regexp::TimeoutError => error
    failure(Importers::FailureMessage.for(error, format_name: import_format.name))
  end

  private
    attr_reader :import_format, :importer

    def validation_error(uploaded_file)
      if uploaded_file.blank?
        "Selecione um arquivo"
      elsif !Import::ALLOWED_EXTENSIONS.include?(extension(uploaded_file))
        "Envie um arquivo .csv ou .pdf"
      elsif uploaded_file.size > Import::MAX_FILE_SIZE
        "Arquivo maior que 5 MB"
      end
    end

    def extension(uploaded_file) = File.extname(uploaded_file.original_filename).delete_prefix(".").downcase

    def failure(message)
      Result.new(rows: [], statement_due_on: nil, printed_total_cents: nil, parsed_total_cents: nil, mismatch_cents: nil, error: message)
    end
end
