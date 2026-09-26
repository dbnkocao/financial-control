require "rails_helper"

RSpec.describe Importers::Result do
  def result(printed:, parsed:)
    described_class.new(rows: [], statement_due_on: nil, printed_total_cents: printed, parsed_total_cents: parsed)
  end

  describe "#mismatch_cents" do
    it "is nil when the totals are equal" do
      expect(result(printed: 54304, parsed: 54304).mismatch_cents).to be_nil
    end

    it "is nil when either total is nil" do
      expect(result(printed: nil, parsed: 54304).mismatch_cents).to be_nil
      expect(result(printed: 54304, parsed: nil).mismatch_cents).to be_nil
      expect(result(printed: nil, parsed: nil).mismatch_cents).to be_nil
    end

    it "is printed minus parsed when they differ" do
      expect(result(printed: 54304, parsed: 50000).mismatch_cents).to eq(4304)
      expect(result(printed: 50000, parsed: 54304).mismatch_cents).to eq(-4304)
    end
  end
end
