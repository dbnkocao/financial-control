require "rails_helper"

RSpec.describe PdfText do
  it "returns the layout text of a PDF" do
    text = described_class.call(file_fixture("nubank_card.pdf").to_s)

    expect(text).to include("Data de vencimento: 09 JAN 2026")
    expect(text).to match(/20 DEZ\s+Pagamento em 20 DEZ\s+−R\$ 310,00/)
  end

  it "rejects a file that is not a PDF" do
    expect { described_class.call(file_fixture("nubank_checking.csv").to_s) }.to raise_error(Importers::UnrecognizedFile)
  end

  it "lets a missing pdftotext binary propagate" do
    allow(Open3).to receive(:capture3).and_raise(Errno::ENOENT)

    expect { described_class.call(file_fixture("nubank_card.pdf").to_s) }.to raise_error(Errno::ENOENT)
  end
end
