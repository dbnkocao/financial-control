require "rails_helper"

RSpec.describe Importers::Format do
  describe ".cents_from_decimal" do
    it "converts a dot-decimal amount to signed cents" do
      expect(described_class.cents_from_decimal("-65.00")).to eq(-6500)
      expect(described_class.cents_from_decimal("1200.50")).to eq(120050)
    end

    it "keeps cents that a Float would round wrong" do
      expect(described_class.cents_from_decimal("0.29")).to eq(29)
      expect(described_class.cents_from_decimal("-1.15")).to eq(-115)
    end
  end

  describe ".cents_from_br" do
    it "converts a Brazilian formatted amount to signed cents" do
      expect(described_class.cents_from_br("1.234,56")).to eq(123456)
      expect(described_class.cents_from_br("-3.915,60")).to eq(-391560)
      expect(described_class.cents_from_br("47,30")).to eq(4730)
    end

    it "accepts a space as the thousands separator, as PDF text extraction may print it" do
      expect(described_class.cents_from_br("3 735,75")).to eq(373575)
      expect(described_class.cents_from_br("-3 735,75")).to eq(-373575)
    end
  end

  describe ".month_from_pt" do
    it "maps the 12 Portuguese month abbreviations to their numbers" do
      months = %w[JAN FEV MAR ABR MAI JUN JUL AGO SET OUT NOV DEZ].map { |abbr| described_class.month_from_pt(abbr) }

      expect(months).to eq((1..12).to_a)
    end
  end

  describe ".month_number" do
    it "reads a 1 or 2 digit numeric month as an integer" do
      expect(described_class.month_number("9")).to eq(9)
      expect(described_class.month_number("09")).to eq(9)
      expect(described_class.month_number("12")).to eq(12)
    end

    it "reads a Portuguese month abbreviation the same way month_from_pt does" do
      expect(described_class.month_number("SET")).to eq(9)
    end
  end

  describe ".reference_month" do
    it "uses the first day of the occurred_on month when there is no installment" do
      month = described_class.reference_month(
        occurred_on: Date.new(2026, 8, 17), description: "SUPERMERCADO EXEMPLO", statement_due_on: Date.new(2026, 9, 9)
      )

      expect(month).to eq(Date.new(2026, 8, 1))
    end

    it "uses the first day of the occurred_on month for checking lines without a due date" do
      month = described_class.reference_month(occurred_on: Date.new(2026, 8, 31), description: "PADARIA MODELO")

      expect(month).to eq(Date.new(2026, 8, 1))
    end

    it "uses the first day of the due date month for an installment, in any case" do
      [ "LOJA EXEMPLO Parcela 3/10", "LOJA EXEMPLO PARCELA 3/10", "loja exemplo parcela 3/10" ].each do |description|
        month = described_class.reference_month(
          occurred_on: Date.new(2025, 11, 20), description:, statement_due_on: Date.new(2026, 9, 9)
        )

        expect(month).to eq(Date.new(2026, 9, 1)), description
      end
    end

    it "uses the occurred_on month for an installment without a due date" do
      month = described_class.reference_month(occurred_on: Date.new(2025, 11, 20), description: "LOJA Parcela 3/10")

      expect(month).to eq(Date.new(2025, 11, 1))
    end
  end
end
