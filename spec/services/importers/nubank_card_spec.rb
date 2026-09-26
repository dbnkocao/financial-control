require "rails_helper"

RSpec.describe Importers::NubankCard do
  let(:text) { file_fixture("nubank_card.txt").read }

  def import(content)
    described_class.new(pdf_text: ->(_path) { content }).call("fatura.pdf")
  end

  def row(occurred_on, description, amount_cents, reference_month)
    Importers::Row.new(occurred_on:, description:, amount_cents:, reference_month:, external_id: nil)
  end

  it "returns purchases and IOF as negative and the payment as positive, with the description as printed" do
    expect(import(text).rows).to eq([
      row(Date.new(2025, 12, 3), "Supermercado Exemplo", -18745, Date.new(2025, 12, 1)),
      row(Date.new(2025, 12, 10), 'IOF de "Servico Digital"', -259, Date.new(2025, 12, 1)),
      row(Date.new(2025, 12, 10), "Servico Digital", -7411, Date.new(2025, 12, 1)),
      row(Date.new(2025, 12, 15), "Padaria Modelo", -2390, Date.new(2025, 12, 1)),
      row(Date.new(2025, 12, 15), "Padaria Modelo", -2390, Date.new(2025, 12, 1)),
      row(Date.new(2026, 1, 2), "Farmacia Exemplo", -5820, Date.new(2026, 1, 1)),
      row(Date.new(2025, 12, 20), "Pagamento em 20 DEZ", 31000, Date.new(2025, 12, 1))
    ])
  end

  it "uses the printed due date as statement_due_on" do
    expect(import(text).statement_due_on).to eq(Date.new(2026, 1, 9))
  end

  it "puts a December purchase on a January statement in the previous year" do
    rows = import(text).rows

    expect(rows.find { |r| r.description == "Padaria Modelo" }.occurred_on).to eq(Date.new(2025, 12, 15))
    expect(rows.find { |r| r.description == "Farmacia Exemplo" }.occurred_on).to eq(Date.new(2026, 1, 2))
  end

  it "keeps a purchase dated on the due date itself in the due date's year" do
    same_day = text.sub("02 JAN         •••• 0000    Farmacia Exemplo", "09 JAN         •••• 0000    Farmacia Exemplo")

    rows = import(same_day).rows

    expect(rows.find { |r| r.description == "Farmacia Exemplo" }.occurred_on).to eq(Date.new(2026, 1, 9))
  end

  it "compares the printed purchase total with the purchases read, leaving IOF out" do
    result = import(text)

    expect(result.printed_total_cents).to eq(36756)
    expect(result.parsed_total_cents).to eq(36756)
    expect(result.mismatch_cents).to be_nil
  end

  it "reports the difference when a purchase line is missing" do
    result = import(text.sub(/^.*Farmacia Exemplo.*\n/, ""))

    expect(result.parsed_total_cents).to eq(36756 - 5820)
    expect(result.mismatch_cents).to eq(5820)
  end

  it "rejects a text without the due date" do
    expect { import(text.sub("Data de vencimento: 09 JAN 2026", "")) }.to raise_error(Importers::UnrecognizedFile)
  end

  it "rejects a text without the TRANSAÇÕES header, even with TRANSAÇÕES elsewhere" do
    without_header = text.sub("TRANSAÇÕES             DE 02 DEZ A 02 JAN", "LANÇAMENTOS")

    expect(without_header).to include("VALOR MÁXIMO PARA TRANSAÇÕES")
    expect { import(without_header) }.to raise_error(Importers::UnrecognizedFile)
  end

  it "rejects an XP statement" do
    expect { import(file_fixture("xp_card.txt").read) }.to raise_error(Importers::UnrecognizedFile)
  end

  it "reports a transaction line out of format with its line number and text" do
    broken = text.sub("R$ 58,20", "R$ 58.20")
    line_number = broken.lines.index { |line| line.include?("Farmacia Exemplo") } + 1

    expect { import(broken) }.to raise_error(Importers::UnreadableLine) { |error|
      expect(error.line_number).to eq(line_number)
      expect(error.text).to eq("02 JAN         •••• 0000    Farmacia Exemplo                                                  R$ 58.20")
    }
  end

  it "reads the fixture PDF with the real PdfText the same way as the text" do
    result = described_class.new.call(file_fixture("nubank_card.pdf").to_s)

    expect(result).to eq(import(text))
  end
end
