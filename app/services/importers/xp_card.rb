class Importers::XpCard
  AMOUNT = /-?\d{1,3}(?:\.\d{3})*,\d{2}/
  DATE = %r{\d{2}/\d{2}/\d{4}}
  CANDIDATE = %r{\A\s*\d{2}/\d{2}/\d{2}\s}
  # Descriptions are single-space separated words; the wide gaps split the columns.
  LINE = %r{\A\s*(?<date>\d{2}/\d{2}/\d{2})\s+(?<description>\S+(?: \S+)*)\s+(?<amount>#{AMOUNT})(?:\s+#{AMOUNT})?\s*\z}
  PRINTED_TOTAL = /Despesas até a emissão desta fatura\s+(?<amount>#{AMOUNT})/

  def initialize(pdf_text: PdfText)
    @pdf_text = pdf_text
  end

  def call(path)
    text = @pdf_text.call(path)
    raise Importers::UnrecognizedFile unless text.include?("Cartão XP")

    lines = text.lines(chomp: true)
    due_on = statement_due_on(lines)
    rows = transaction_rows(lines, due_on)

    Importers::Result.new(
      rows:, statement_due_on: due_on, printed_total_cents: printed_total_cents(text), parsed_total_cents: expenses_cents(rows)
    )
  end

  private
    def statement_due_on(lines)
      date = lines.each_cons(2).lazy
        .filter_map { |line, below| below[DATE] if line.include?("Vencimento") }
        .first

      if date
        Date.strptime(date, "%d/%m/%Y")
      else
        raise Importers::UnrecognizedFile
      end
    rescue Date::Error
      raise Importers::UnrecognizedFile
    end

    def transaction_rows(lines, due_on)
      lines.each.with_index(1)
        .select { |line, _| line.match?(CANDIDATE) }
        .map { |line, line_number| row_from(line, line_number, due_on) }
    end

    def row_from(line, line_number, due_on)
      match = LINE.match(line) or raise Importers::UnreadableLine.new(line_number:, text: line.strip)
      occurred_on = Date.strptime(match[:date], "%d/%m/%y")
      description = match[:description]

      Importers::Row.new(
        occurred_on:,
        description:,
        amount_cents: -Importers::Format.cents_from_br(match[:amount]),
        reference_month: Importers::Format.reference_month(occurred_on:, description:, statement_due_on: due_on),
        external_id: nil
      )
    rescue Date::Error
      raise Importers::UnreadableLine.new(line_number:, text: line.strip)
    end

    def expenses_cents(rows)
      -rows.select { |row| row.amount_cents.negative? }.sum(&:amount_cents)
    end

    def printed_total_cents(text)
      match = PRINTED_TOTAL.match(text)

      if match
        Importers::Format.cents_from_br(match[:amount])
      end
    end
end
