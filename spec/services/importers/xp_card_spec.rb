require "rails_helper"

RSpec.describe Importers::XpCard do
  let(:text) { file_fixture("xp_card.txt").read }

  def import(content)
    described_class.new(pdf_text: ->(_path) { content }).call("fatura.pdf")
  end

  def row(occurred_on, description, amount_cents, reference_month)
    Importers::Row.new(occurred_on:, description:, amount_cents:, reference_month:, external_id: nil)
  end

  it "inverts the printed amounts and keeps the description as printed" do
    expect(import(text).rows).to eq([
      row(Date.new(2025, 11, 20), "CURSO EXEMPLO - Parcela 2/5", -15000, Date.new(2026, 9, 1)),
      row(Date.new(2026, 8, 3), "SUPERMERCADO EXEMPLO", -4730, Date.new(2026, 8, 1)),
      row(Date.new(2026, 8, 12), "PADARIA MODELO", -1850, Date.new(2026, 8, 1)),
      row(Date.new(2026, 7, 14), "LOJA EXEMPLO ESTORNO", 790, Date.new(2026, 7, 1)),
      row(Date.new(2026, 8, 11), "Pagamentos Validos Normais", 391560, Date.new(2026, 8, 1)),
      row(Date.new(2026, 8, 19), "IOF Transacoes Exterior R$", -427, Date.new(2026, 8, 1)),
      row(Date.new(2026, 8, 19), "SERVICO DIGITAL EXEMPLO", -9500, Date.new(2026, 8, 1)),
      row(Date.new(2026, 8, 20), "POSTO EXEMPLO", -18435, Date.new(2026, 8, 1))
    ])
  end

  it "turns a purchase of 47,30 into -4730 and a credit of -3.915,60 into 391560" do
    rows = import(text).rows

    expect(rows.find { |r| r.description == "SUPERMERCADO EXEMPLO" }.amount_cents).to eq(-4730)
    expect(rows.find { |r| r.description == "Pagamentos Validos Normais" }.amount_cents).to eq(391560)
  end

  it "keeps the original 2025 date of an installment and puts it in the due date month" do
    installment = import(text).rows.find { |r| r.description == "CURSO EXEMPLO - Parcela 2/5" }

    expect(installment.occurred_on).to eq(Date.new(2025, 11, 20))
    expect(installment.reference_month).to eq(Date.new(2026, 9, 1))
  end

  it "uses the date printed below Vencimento as statement_due_on" do
    expect(import(text).statement_due_on).to eq(Date.new(2026, 9, 9))
  end

  it "does not turn Subtotal lines or cardholder headers into transactions" do
    descriptions = import(text).rows.map(&:description)

    expect(text).to include("Subtotal", "FULANO DE TAL - 0000********0001")
    expect(descriptions.grep(/Subtotal|FULANO|Descrição/)).to eq([])
  end

  it "compares the printed expenses with the sum of the positive values" do
    result = import(text)

    expect(result.printed_total_cents).to eq(49942)
    expect(result.parsed_total_cents).to eq(49942)
    expect(result.mismatch_cents).to be_nil
  end

  it "reports the difference when a purchase line is missing" do
    result = import(text.sub(/^.*POSTO EXEMPLO.*\n/, ""))

    expect(result.parsed_total_cents).to eq(49942 - 18435)
    expect(result.mismatch_cents).to eq(18435)
  end

  it "rejects a text without Cartão XP" do
    expect { import(text.gsub("Cartão XP", "Cartão")) }.to raise_error(Importers::UnrecognizedFile)
  end

  it "rejects a text without a date below Vencimento" do
    without_due_date = text.sub(/^ +09\/09\/2026 +R\$.*\n/, "\n")

    expect(without_due_date).to include("Vencimento")
    expect { import(without_due_date) }.to raise_error(Importers::UnrecognizedFile)
  end

  it "rejects a Nubank statement" do
    expect { import(file_fixture("nubank_card.txt").read) }.to raise_error(Importers::UnrecognizedFile)
  end

  it "reports a transaction line out of format with its line number and text" do
    broken = text.sub("18,50", "18.50")
    line_number = broken.lines.index { |line| line.include?("PADARIA MODELO") } + 1

    expect { import(broken) }.to raise_error(Importers::UnreadableLine) { |error|
      expect(error.line_number).to eq(line_number)
      expect(error.text).to eq("12/08/26        PADARIA MODELO                                                                        18.50        0,00")
    }
  end

  it "reads the fixture PDF with the real PdfText the same way as the text" do
    result = described_class.new.call(file_fixture("xp_card.pdf").to_s)

    expect(result).to eq(import(text))
  end
end
