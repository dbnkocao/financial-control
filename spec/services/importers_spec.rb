require "rails_helper"

RSpec.describe Importers do
  describe ".for" do
    it "returns an instance of the importer registered for each account kind" do
      checking = stub_const("Importers::NubankChecking", Class.new)
      nubank_card = stub_const("Importers::NubankCard", Class.new)
      xp_card = stub_const("Importers::XpCard", Class.new)

      expect(described_class.for("nubank_checking")).to be_an_instance_of(checking)
      expect(described_class.for("nubank_card")).to be_an_instance_of(nubank_card)
      expect(described_class.for("xp_card")).to be_an_instance_of(xp_card)
    end

    it "covers every account kind" do
      expect(described_class::BY_KIND.keys).to match_array(Account.kinds.keys)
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
