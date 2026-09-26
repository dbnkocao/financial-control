class Importers::NubankChecking
  HEADER = %w[Data Valor Identificador Descrição].freeze

  def call(path)
    rows = read(path).each.with_index(2).map { |line, line_number| row_from(line, line_number) }

    Importers::Result.new(rows:, statement_due_on: nil, printed_total_cents: nil, parsed_total_cents: nil)
  end

  private
    def read(path)
      table = CSV.read(path, encoding: "bom|utf-8", headers: true)

      if table.headers == HEADER
        table
      else
        raise Importers::UnrecognizedFile
      end
    rescue CSV::MalformedCSVError, ArgumentError
      raise Importers::UnrecognizedFile
    end

    def row_from(line, line_number)
      date, amount, identifier, description = line.fields
      raise ArgumentError, "missing field" if [ date, amount, identifier, description ].any?(&:blank?)

      occurred_on = Date.strptime(date, "%d/%m/%Y")

      Importers::Row.new(
        occurred_on:,
        description:,
        amount_cents: Importers::Format.cents_from_decimal(amount),
        reference_month: Importers::Format.reference_month(occurred_on:, description:),
        external_id: identifier
      )
    rescue ArgumentError
      raise Importers::UnreadableLine.new(line_number:, text: line.to_csv.chomp)
    end
end
