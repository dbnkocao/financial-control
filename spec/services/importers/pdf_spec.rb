require "rails_helper"

RSpec.describe Importers::Pdf do
  def row(occurred_on, description, amount_cents, reference_month)
    Importers::Row.new(occurred_on:, description:, amount_cents:, reference_month:, external_id: nil)
  end

  describe "Cartão Nubank" do
    let(:import_format) { build_stubbed(:import_format, :cartao_nubank) }
    let(:text) { file_fixture("nubank_card.txt").read }

    def import(content)
      described_class.new(import_format, pdf_text: ->(_path) { content }).call("fatura.pdf")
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

    it "reports a line whose captured amount is not a number as unreadable" do
      loose_amount = import_format.line_pattern.sub('\d{1,3}(?:\.\d{3})*,\d{2}', '[\d.,]+')
      format = build_stubbed(:import_format, :cartao_nubank, line_pattern: loose_amount)
      broken = text.sub("R$ 58,20", "R$ 58,2,0")
      line_number = broken.lines.index { |line| line.include?("Farmacia Exemplo") } + 1

      expect { described_class.new(format, pdf_text: ->(_path) { broken }).call("fatura.pdf") }
        .to raise_error(Importers::UnreadableLine) { |error| expect(error.line_number).to eq(line_number) }
    end

    it "reads the fixture PDF with the real PdfText the same way as the text" do
      result = described_class.new(import_format).call(file_fixture("nubank_card.pdf").to_s)

      expect(result).to eq(import(text))
    end

    it "leaves the mismatch nil when the format has no printed_total_pattern" do
      format = build_stubbed(:import_format, :cartao_nubank, printed_total_pattern: nil)

      result = described_class.new(format, pdf_text: ->(_path) { text }).call("fatura.pdf")

      expect(result.printed_total_cents).to be_nil
      expect(result.mismatch_cents).to be_nil
    end

    it "uses the first occurrence when the due date pattern matches more than once" do
      duplicated = "Data de vencimento: 01 JAN 2020\n#{text}"

      expect(import(duplicated).statement_due_on).to eq(Date.new(2020, 1, 1))
    end
  end

  describe "Cartão Nubank, fatura completa" do
    let(:import_format) { build_stubbed(:import_format, :cartao_nubank) }

    it "reads every transaction of a multi-page statement and matches the printed total" do
      result = described_class.new(import_format).call(file_fixture("nubank_card_full.pdf").to_s)

      expect(result.statement_due_on).to eq(Date.new(2026, 11, 9))
      expect(result.rows.size).to eq(21)
      expect(result.printed_total_cents).to eq(159440)
      expect(result.parsed_total_cents).to eq(159440)
      expect(result.rows.last).to eq(row(Date.new(2026, 10, 6), "Pagamento em 06 OUT", 47809, Date.new(2026, 10, 1)))
    end

    it "reads the text fixture the same way as the PDF" do
      from_text = described_class.new(import_format, pdf_text: ->(_path) { file_fixture("nubank_card_full.txt").read }).call("fatura.pdf")

      expect(from_text).to eq(described_class.new(import_format).call(file_fixture("nubank_card_full.pdf").to_s))
    end
  end

  describe "Cartão XP, fatura completa" do
    let(:import_format) { build_stubbed(:import_format, :cartao_xp) }

    it "reads every transaction of a multi-page statement, with the split payment as a credit" do
      result = described_class.new(import_format).call(file_fixture("xp_card_full.pdf").to_s)

      expect(result.statement_due_on).to eq(Date.new(2026, 11, 10))
      expect(result.rows.size).to eq(62)
      expect(result.rows.find { |r| r.description == "Pagamentos Validos Normais" }.amount_cents).to eq(275499)
      expect(result.printed_total_cents).to eq(768128)
      expect(result.parsed_total_cents).to eq(768128)
    end

    it "reads the text fixture the same way as the PDF" do
      from_text = described_class.new(import_format, pdf_text: ->(_path) { file_fixture("xp_card_full.txt").read }).call("fatura.pdf")

      expect(from_text).to eq(described_class.new(import_format).call(file_fixture("xp_card_full.pdf").to_s))
    end
  end

  describe "Cartão XP" do
    let(:import_format) { build_stubbed(:import_format, :cartao_xp) }
    let(:text) { file_fixture("xp_card.txt").read }

    def import(content)
      described_class.new(import_format, pdf_text: ->(_path) { content }).call("fatura.pdf")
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

    it "treats a line followed by a lone minus sign as a credit, whatever the amount" do
      split = text
        .sub(/^(.*SUPERMERCADO EXEMPLO\s+)47,30(.*)$/) { "#{$1}754,99#{$2}\n   -" }
        .sub(/^(.*POSTO EXEMPLO\s+)184,35(.*)$/) { "#{$1}1 234,56#{$2}\n   - ." }
      rows = import(split).rows

      expect(rows.find { |r| r.description == "SUPERMERCADO EXEMPLO" }.amount_cents).to eq(75499)
      expect(rows.find { |r| r.description == "POSTO EXEMPLO" }.amount_cents).to eq(123456)
      expect(rows.find { |r| r.description == "PADARIA MODELO" }.amount_cents).to eq(-1850)
    end

    it "ignores the line below when the format has no credit marker" do
      split = text.sub(/^(.*SUPERMERCADO EXEMPLO.*)$/) { "#{$1}\n   -" }
      without_marker = build_stubbed(:import_format, :cartao_xp, credit_marker_pattern: nil)
      rows = described_class.new(without_marker, pdf_text: ->(_path) { split }).call("fatura.pdf").rows

      expect(rows.find { |r| r.description == "SUPERMERCADO EXEMPLO" }.amount_cents).to eq(-4730)
    end

    it "reads the fixture PDF with the real PdfText the same way as the text" do
      result = described_class.new(import_format).call(file_fixture("xp_card.pdf").to_s)

      expect(result).to eq(import(text))
    end
  end
end
