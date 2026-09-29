require "rails_helper"

RSpec.describe ImportFormats::Preview do
  let(:import_format) { build_stubbed(:import_format, :conta_nubank) }

  def upload(filename, size: nil)
    path = file_fixture(filename).to_s
    double("uploaded file", original_filename: filename, size: size || File.size(path), path: path)
  end

  describe "a recognized file" do
    it "returns the rows, due date and totals without creating anything" do
      result = described_class.new(import_format).call(upload("nubank_checking.csv"))

      expect(result.error).to be_nil
      expect(result.rows.size).to eq(4)
      expect(result.statement_due_on).to be_nil
      expect(Import.count).to eq(0)
      expect(Transaction.count).to eq(0)
    end
  end

  describe "domain errors from the importer" do
    it "reports an unrecognized file with the format name" do
      importer = ->(_path) { raise Importers::UnrecognizedFile }

      result = described_class.new(import_format, importer:).call(upload("nubank_checking.csv"))

      expect(result.error).to eq("Arquivo não reconhecido como Conta Nubank")
      expect(result.rows).to eq([])
    end

    it "reports an unreadable line with its number and text" do
      importer = ->(_path) { raise Importers::UnreadableLine.new(line_number: 3, text: "linha ruim") }

      result = described_class.new(import_format, importer:).call(upload("nubank_checking.csv"))

      expect(result.error).to eq("Linha 3 não pôde ser lida: linha ruim")
    end

    it "reports a pattern timeout" do
      importer = ->(_path) { raise Regexp::TimeoutError, "timed out" }

      result = described_class.new(import_format, importer:).call(upload("nubank_checking.csv"))

      expect(result.error).to eq("Padrão do formato demorou demais para ler o arquivo")
    end
  end

  describe "upload validation" do
    it "requires a file" do
      result = described_class.new(import_format).call(nil)

      expect(result.error).to eq("Selecione um arquivo")
    end

    it "rejects an extension other than csv or pdf" do
      result = described_class.new(import_format).call(upload("nubank_card.txt"))

      expect(result.error).to eq("Envie um arquivo .csv ou .pdf")
    end

    it "rejects a file larger than 5 MB" do
      result = described_class.new(import_format).call(upload("nubank_checking.csv", size: 5.megabytes + 1))

      expect(result.error).to eq("Arquivo maior que 5 MB")
    end
  end
end
