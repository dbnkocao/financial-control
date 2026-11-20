module Importers::Format
  MONTHS = %w[JAN FEV MAR ABR MAI JUN JUL AGO SET OUT NOV DEZ].each.with_index(1).to_h.freeze
  INSTALLMENT = %r{parcela \d+/\d+}i

  def self.cents_from_decimal(amount) = (BigDecimal(amount) * 100).to_i

  # PDF text extraction may print the thousands separator as a space ("3 735,75").
  def self.cents_from_br(amount) = cents_from_decimal(amount.gsub(/[.[:space:]]/, "").tr(",", "."))

  def self.month_from_pt(abbreviation) = MONTHS.fetch(abbreviation)

  def self.month_number(text) = text.match?(/\A\d{1,2}\z/) ? Integer(text, 10) : month_from_pt(text)

  def self.reference_month(occurred_on:, description:, statement_due_on: nil)
    if statement_due_on && description.match?(INSTALLMENT)
      statement_due_on.beginning_of_month
    else
      occurred_on.beginning_of_month
    end
  end
end
