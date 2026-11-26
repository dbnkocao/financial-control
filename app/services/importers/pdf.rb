class Importers::Pdf
  def initialize(import_format, pdf_text: PdfText)
    @import_format = import_format
    @pdf_text = pdf_text
  end

  def call(path)
    text = pdf_text.call(path)
    check_identification(text)
    due_on = statement_due_on(text)
    lines = text.lines(chomp: true)
    rows = transaction_lines(lines).map { |line, line_number| row_from(line, line_number, due_on, lines[line_number]) }

    Importers::Result.new(
      rows:, statement_due_on: due_on,
      printed_total_cents: printed_total_cents(text), parsed_total_cents: parsed_total_cents(rows)
    )
  end

  private
    attr_reader :import_format, :pdf_text

    def check_identification(text)
      identification_text = import_format.identification_text
      raise Importers::UnrecognizedFile if identification_text.present? && !text.include?(identification_text)
    end

    def statement_due_on(text)
      return nil if import_format.due_date_pattern.blank?

      match = due_date_regex.match(text)
      raise Importers::UnrecognizedFile if match.nil?

      Date.new(match[:year].to_i, Importers::Format.month_number(match[:month]), match[:day].to_i)
    rescue Date::Error
      raise Importers::UnrecognizedFile
    end

    def transaction_lines(lines)
      numbered = lines.each.with_index(1)
      numbered = numbered.drop(section_start(lines) + 1) if import_format.section_pattern.present?
      numbered.select { |line, _| line.match?(candidate_regex) }
    end

    def section_start(lines)
      lines.index { |line| line.match?(section_regex) } or raise Importers::UnrecognizedFile
    end

    def row_from(line, line_number, due_on, next_line)
      match = line_regex.match(line) or raise Importers::UnreadableLine.new(line_number:, text: line.strip)
      occurred_on = occurred_on_for(match, due_on)
      description = match[:description]

      Importers::Row.new(
        occurred_on:,
        description:,
        amount_cents: amount_cents_for(match, next_line),
        reference_month: Importers::Format.reference_month(occurred_on:, description:, statement_due_on: due_on),
        external_id: nil
      )
    rescue ArgumentError, Date::Error
      raise Importers::UnreadableLine.new(line_number:, text: line.strip)
    end

    def occurred_on_for(match, due_on)
      if line_regex.names.include?("date")
        Date.strptime(match[:date], import_format.date_format)
      else
        date = Date.new(due_on.year, Importers::Format.month_number(match[:month]), match[:day].to_i)
        date > due_on ? date.prev_year : date
      end
    end

    def amount_cents_for(match, next_line)
      raw = parse_amount(match[:amount])

      if credit?(match, next_line)
        raw.abs
      else
        import_format.negate? ? -raw : raw
      end
    end

    def credit?(match, next_line) = credit_group?(match) || credit_marker_below?(next_line)

    def credit_group?(match) = line_regex.names.include?("credit") && match[:credit].present?

    def credit_marker_below?(next_line)
      import_format.credit_marker_pattern.present? && next_line.present? && next_line.match?(credit_marker_regex)
    end

    def parse_amount(text) = import_format.decimal_point? ? Importers::Format.cents_from_decimal(text) : Importers::Format.cents_from_br(text)

    def parsed_total_cents(rows)
      -rows.select { |row| row.amount_cents.negative? && !excluded_from_total?(row) }.sum(&:amount_cents)
    end

    def excluded_from_total?(row)
      prefix = import_format.total_excluded_prefix
      prefix.present? && row.description.start_with?(prefix)
    end

    def printed_total_cents(text)
      return nil if import_format.printed_total_pattern.blank?

      match = printed_total_regex.match(text)
      parse_amount(match[:amount]) if match
    end

    def due_date_regex = @due_date_regex ||= Regexp.new(import_format.due_date_pattern)
    def section_regex = @section_regex ||= Regexp.new(import_format.section_pattern)
    def candidate_regex = @candidate_regex ||= Regexp.new(import_format.candidate_pattern)
    def line_regex = @line_regex ||= Regexp.new(import_format.line_pattern)
    def credit_marker_regex = @credit_marker_regex ||= Regexp.new(import_format.credit_marker_pattern)
    def printed_total_regex = @printed_total_regex ||= Regexp.new(import_format.printed_total_pattern)
end
