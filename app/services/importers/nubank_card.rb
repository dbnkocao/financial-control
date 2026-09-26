class Importers::NubankCard
  DUE_DATE = /Data de vencimento: (?<day>\d{2}) (?<month>[A-Z]{3}) (?<year>\d{4})/
  SECTION = /\A\s*TRANSAÇÕES\s/
  CANDIDATE = /\A\s*\d{2} [A-Z]{3}\s/
  LINE = /\A\s*(?<day>\d{2}) (?<month>[A-Z]{3})\s+(?:•••• \d{4}\s+)?(?<description>\S.*?)\s+(?<credit>−)?R\$ (?<amount>\d{1,3}(?:\.\d{3})*,\d{2})\s*\z/
  PRINTED_TOTAL = /Total de compras de todos os cartões.*R\$ (?<amount>\d{1,3}(?:\.\d{3})*,\d{2})/

  def initialize(pdf_text: PdfText)
    @pdf_text = pdf_text
  end

  def call(path)
    lines = @pdf_text.call(path).lines(chomp: true)
    due_on = statement_due_on(lines)
    rows = transaction_rows(lines, due_on)

    Importers::Result.new(
      rows:, statement_due_on: due_on, printed_total_cents: printed_total_cents(lines), parsed_total_cents: purchases_cents(rows)
    )
  end

  private
    def statement_due_on(lines)
      match = lines.lazy.filter_map { |line| DUE_DATE.match(line) }.first

      if match
        Date.new(match[:year].to_i, Importers::Format.month_from_pt(match[:month]), match[:day].to_i)
      else
        raise Importers::UnrecognizedFile
      end
    rescue KeyError, Date::Error
      raise Importers::UnrecognizedFile
    end

    def transaction_rows(lines, due_on)
      section = lines.index { |line| line.match?(SECTION) } or raise Importers::UnrecognizedFile

      lines.each.with_index(1).drop(section + 1)
        .select { |line, _| line.match?(CANDIDATE) }
        .map { |line, line_number| row_from(line, line_number, due_on) }
    end

    def row_from(line, line_number, due_on)
      match = LINE.match(line) or raise Importers::UnreadableLine.new(line_number:, text: line.strip)
      occurred_on = occurred_on(match, due_on)
      description = match[:description]
      cents = Importers::Format.cents_from_br(match[:amount])
      amount_cents = match[:credit] ? cents : -cents
      reference_month = Importers::Format.reference_month(occurred_on:, description:, statement_due_on: due_on)

      Importers::Row.new(occurred_on:, description:, amount_cents:, reference_month:, external_id: nil)
    rescue KeyError, Date::Error
      raise Importers::UnreadableLine.new(line_number:, text: line.strip)
    end

    def occurred_on(match, due_on)
      date = Date.new(due_on.year, Importers::Format.month_from_pt(match[:month]), match[:day].to_i)

      if date > due_on
        date.prev_year
      else
        date
      end
    end

    def purchases_cents(rows)
      -rows.select { |row| row.amount_cents.negative? && !row.description.start_with?("IOF") }.sum(&:amount_cents)
    end

    def printed_total_cents(lines)
      match = lines.lazy.filter_map { |line| PRINTED_TOTAL.match(line) }.first

      if match
        Importers::Format.cents_from_br(match[:amount])
      end
    end
end
