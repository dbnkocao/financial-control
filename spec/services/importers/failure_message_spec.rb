require "rails_helper"

RSpec.describe Importers::FailureMessage do
  describe ".for" do
    it "names the format on an unrecognized file" do
      message = described_class.for(Importers::UnrecognizedFile.new, format_name: "Cartão XP")

      expect(message).to eq("Arquivo não reconhecido como Cartão XP")
    end

    it "cuts the line text at 80 characters on an unreadable line" do
      error = Importers::UnreadableLine.new(line_number: 4, text: "x" * 90)

      message = described_class.for(error, format_name: "Cartão XP")

      expect(message).to eq("Linha 4 não pôde ser lida: #{"x" * 77}...")
    end

    it "reports the timeout on a regex that took too long" do
      message = described_class.for(Regexp::TimeoutError.new("timed out"), format_name: "Cartão XP")

      expect(message).to eq("Padrão do formato demorou demais para ler o arquivo")
    end
  end
end
