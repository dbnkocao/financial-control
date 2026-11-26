require "rails_helper"

RSpec.describe DefaultImportFormats do
  let(:user) { create(:user) }

  def named_groups(pattern) = Regexp.new(pattern).names.sort

  before { described_class.new.create_for(user) }

  it "creates exactly the 3 default formats" do
    expect(user.import_formats.pluck(:name)).to contain_exactly("Conta Nubank", "Cartão Nubank", "Cartão XP")
  end

  describe "Conta Nubank" do
    subject(:format) { user.import_formats.find_by!(name: "Conta Nubank") }

    it "reads the Nubank checking account export" do
      expect(format.file_type).to eq("csv")
      expect(format.csv_header).to eq("Data,Valor,Identificador,Descrição")
      expect([ format.date_column, format.amount_column, format.description_column, format.identifier_column ])
        .to eq([ "Data", "Valor", "Descrição", "Identificador" ])
      expect(format.date_format).to eq("%d/%m/%Y")
      expect(format.amount_format).to eq("decimal_point")
      expect(format.sign).to eq("as_is")
    end
  end

  describe "Cartão Nubank" do
    subject(:format) { user.import_formats.find_by!(name: "Cartão Nubank") }

    it "matches the due date printed on the statement" do
      match = Regexp.new(format.due_date_pattern, Regexp::MULTILINE).match("Data de vencimento: 09 JAN 2026")

      expect(named_groups(format.due_date_pattern)).to eq(%w[day month year])
      expect(match.values_at(:day, :month, :year)).to eq(%w[09 JAN 2026])
    end

    it "matches the TRANSAÇÕES section header" do
      expect(format.section_pattern).to be_present
      expect(Regexp.new(format.section_pattern)).to match("TRANSAÇÕES             DE 02 DEZ A 02 JAN")
    end

    it "matches a purchase line and a credit line" do
      expect(named_groups(format.line_pattern)).to eq(%w[amount credit day description month])

      purchase = Regexp.new(format.line_pattern).match(
        "                  02 JAN         •••• 0000    Farmacia Exemplo                                                  R$ 58,20"
      )
      expect(purchase.values_at(:day, :month, :description, :amount, :credit)).to eq(
        [ "02", "JAN", "Farmacia Exemplo", "58,20", nil ]
      )

      credit = Regexp.new(format.line_pattern).match(
        "                  20 DEZ             Pagamento em 20 DEZ                                                      −R$ 310,00"
      )
      expect(credit.values_at(:day, :month, :description, :amount, :credit)).to eq(
        [ "20", "DEZ", "Pagamento em 20 DEZ", "310,00", "−" ]
      )

      expect(format.amount_format).to eq("decimal_comma")
      expect(format.sign).to eq("negate")
    end

    it "matches the printed purchase total and excludes IOF from the parsed total" do
      match = Regexp.new(format.printed_total_pattern).match(
        "Total de compras de todos os cartões, 02 DEZ a 02 JAN                                        R$ 367,56"
      )

      expect(match[:amount]).to eq("367,56")
      expect(format.total_excluded_prefix).to eq("IOF")
    end
  end

  describe "Cartão XP" do
    subject(:format) { user.import_formats.find_by!(name: "Cartão XP") }

    it "recognizes the identification text" do
      expect(format.identification_text).to eq("Cartão XP")
    end

    it "matches the due date printed below the Vencimento label" do
      text = "                 Vencimento                                        Pagamento total\n" \
             "                 09/09/2026                                           R$ 491,52\n"
      match = Regexp.new(format.due_date_pattern, Regexp::MULTILINE).match(text)

      expect(named_groups(format.due_date_pattern)).to eq(%w[day month year])
      expect(match.values_at(:day, :month, :year)).to eq(%w[09 09 2026])
    end

    it "matches a transaction line" do
      expect(named_groups(format.line_pattern)).to eq(%w[amount date description])

      match = Regexp.new(format.line_pattern).match(
        " 03/08/26        SUPERMERCADO EXEMPLO                                                                  47,30        0,00"
      )
      expect(match.values_at(:date, :description, :amount)).to eq([ "03/08/26", "SUPERMERCADO EXEMPLO", "47,30" ])

      expect(format.date_format).to eq("%d/%m/%y")
      expect(format.amount_format).to eq("decimal_comma")
      expect(format.sign).to eq("negate")
    end

    it "matches an amount whose thousands dot the PDF text printed as a space, with or without the second column" do
      line = Regexp.new(format.line_pattern)

      expect(line.match(" 07/10/26            Pagamentos Validos Normais                                     2 754,99")
        .values_at(:description, :amount)).to eq([ "Pagamentos Validos Normais", "2 754,99" ])
      expect(line.match(" 07/10/26  ESTORNO LOJA   1 234,56     0,00").values_at(:description, :amount))
        .to eq([ "ESTORNO LOJA", "1 234,56" ])
    end

    it "matches a line with a single space before the amount" do
      match = Regexp.new(format.line_pattern).match(" 03/08/26        IOF Transacoes Exterior R$ 4,27")

      expect(match.values_at(:description, :amount)).to eq([ "IOF Transacoes Exterior R$", "4,27" ])
    end

    it "marks as credit the line below a transaction that holds only the minus sign" do
      marker = Regexp.new(format.credit_marker_pattern)

      expect(marker).to match("                                                 - .")
      expect(marker).to match("                                                 -")
      expect(marker).not_to match("       -    -")
      expect(marker).not_to match(" 07/10/26  LOJA   10,00")
    end

    it "matches the printed expenses total" do
      match = Regexp.new(format.printed_total_pattern).match(
        " Despesas até a emissão desta fatura                                                                              499,42"
      )

      expect(match[:amount]).to eq("499,42")
    end
  end
end
