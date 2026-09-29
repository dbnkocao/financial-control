require "rails_helper"

RSpec.describe ImportFormat, type: :model do
  let(:user) { create(:user) }

  describe "name" do
    it "is unique per user without regard to case" do
      create(:import_format, :csv, user: user, name: "Meu formato")
      format = build(:import_format, :csv, user: user, name: "meu formato")

      expect(format).not_to be_valid
      expect(format.errors[:name]).to be_present
    end

    it "can repeat another user's format name" do
      create(:import_format, :csv, name: "Meu formato")

      expect(build(:import_format, :csv, user: user, name: "Meu formato")).to be_valid
    end

    it "is required" do
      format = build(:import_format, :csv, name: "")

      expect(format).not_to be_valid
      expect(format.errors[:name]).to be_present
    end
  end

  describe "file_type csv" do
    it "is valid with all the required fields present" do
      expect(build(:import_format, :csv)).to be_valid
    end

    %i[csv_header date_column amount_column description_column date_format].each do |field|
      it "requires #{field}" do
        format = build(:import_format, :csv, field => "")

        expect(format).not_to be_valid
        expect(format.errors[field]).to be_present
      end
    end

    it "blanks the pdf-only fields even when they are sent" do
      format = create(:import_format, :csv, line_pattern: '(?<amount>\d+)', identification_text: "Cartão XP")

      expect(format.line_pattern).to be_nil
      expect(format.identification_text).to be_nil
    end
  end

  describe "file_type pdf" do
    it "is valid with all the required fields present" do
      expect(build(:import_format, :pdf)).to be_valid
    end

    %i[candidate_pattern line_pattern].each do |field|
      it "requires #{field}" do
        format = build(:import_format, :pdf, field => "")

        expect(format).not_to be_valid
        expect(format.errors[field]).to be_present
      end
    end

    it "blanks the csv-only fields even when they are sent" do
      format = create(:import_format, :pdf, csv_header: "Data,Valor", identifier_column: "Id")

      expect(format.csv_header).to be_nil
      expect(format.identifier_column).to be_nil
    end
  end

  describe ".ordered" do
    it "sorts by name without regard to case" do
      create(:import_format, :csv, user: user, name: "banana")
      create(:import_format, :csv, user: user, name: "Abacaxi")

      expect(user.import_formats.ordered.map(&:name)).to eq([ "Abacaxi", "banana" ])
    end
  end
end
