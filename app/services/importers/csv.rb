class Importers::Csv
  def initialize(import_format)
    @import_format = import_format
  end

  def call(path)
    rows = read(path).each.with_index(2).map { |line, line_number| row_from(line, line_number) }

    Importers::Result.new(rows:, statement_due_on: nil, printed_total_cents: nil, parsed_total_cents: nil)
  end

  private
    attr_reader :import_format

    def read(path)
      table = ::CSV.read(path, encoding: "bom|utf-8", headers: true)

      if table.headers == import_format.csv_header.split(",")
        table
      else
        raise Importers::UnrecognizedFile
      end
    rescue ::CSV::MalformedCSVError, ArgumentError
      raise Importers::UnrecognizedFile
    end

    def row_from(line, line_number)
      required_columns.each { |column| raise ArgumentError, "missing field" if line[column].blank? }

      date = line[import_format.date_column]
      description = line[import_format.description_column]
      occurred_on = Date.strptime(date, import_format.date_format)

      Importers::Row.new(
        occurred_on:,
        description:,
        amount_cents: amount_cents_for(line),
        reference_month: Importers::Format.reference_month(occurred_on:, description:),
        external_id: import_format.identifier_column && line[import_format.identifier_column]
      )
    rescue ArgumentError, Date::Error
      raise Importers::UnreadableLine.new(line_number:, text: line.to_csv.chomp)
    end

    def required_columns
      [
        import_format.date_column, import_format.amount_column,
        import_format.description_column, import_format.identifier_column
      ].compact
    end

    def amount_cents_for(line)
      raw = line[import_format.amount_column]
      cents = import_format.decimal_point? ? Importers::Format.cents_from_decimal(raw) : Importers::Format.cents_from_br(raw)

      import_format.negate? ? -cents : cents
    end
end
