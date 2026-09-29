require "rails_helper"

RSpec.describe Importers do
  describe ".for" do
    it "returns an Importers::Csv for a csv format" do
      csv_class = stub_const("Importers::Csv", Class.new { def initialize(*); end })
      import_format = build_stubbed(:import_format, :csv)

      expect(described_class.for(import_format)).to be_an_instance_of(csv_class)
    end

    it "returns an Importers::Pdf for a pdf format" do
      pdf_class = stub_const("Importers::Pdf", Class.new { def initialize(*, **); end })
      import_format = build_stubbed(:import_format, :pdf)

      expect(described_class.for(import_format)).to be_an_instance_of(pdf_class)
    end
  end

  describe Importers::UnreadableLine do
    it "carries the line number and the raw text" do
      error = described_class.new(line_number: 4, text: "01/08/2026,abc,id,PADARIA MODELO")

      expect(error.line_number).to eq(4)
      expect(error.text).to eq("01/08/2026,abc,id,PADARIA MODELO")
    end
  end
end
