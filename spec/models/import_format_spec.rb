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
      format = create(:import_format, :csv, line_pattern: '(?<amount>\d+)', credit_marker_pattern: '\A-\z', identification_text: "Cartão XP")

      expect(format.line_pattern).to be_nil
      expect(format.credit_marker_pattern).to be_nil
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

  describe "pattern fields" do
    it "reports the Ruby compiler message when a pattern does not compile" do
      invalid_pattern = "(["
      compiler_message = begin
        Regexp.new(invalid_pattern)
      rescue RegexpError => e
        e.message
      end

      format = build(:import_format, :pdf, line_pattern: invalid_pattern)

      expect(format).not_to be_valid
      expect(format.errors[:line_pattern]).to eq([ compiler_message ])
    end

    it "checks that credit_marker_pattern compiles" do
      format = build(:import_format, :pdf, credit_marker_pattern: "([")

      expect(format).not_to be_valid
      expect(format.errors[:credit_marker_pattern]).to be_present
    end

    it "requires the amount group in line_pattern" do
      format = build(:import_format, :pdf, line_pattern: '(?<day>\d{2})/(?<month>\d{2})\s+(?<description>.+)')

      expect(format).not_to be_valid
      expect(format.errors[:line_pattern]).to eq([ "O padrão da linha precisa do grupo amount" ])
    end

    it "lists every missing group in line_pattern, in description, amount order" do
      format = build(:import_format, :pdf, line_pattern: '(?<day>\d{2})/(?<month>\d{2})')

      expect(format).not_to be_valid
      expect(format.errors[:line_pattern]).to eq([ "O padrão da linha precisa dos grupos description e amount" ])
    end

    it "requires due_date_pattern when line_pattern uses day and month without date" do
      format = build(:import_format, :pdf, due_date_pattern: "")

      expect(format).not_to be_valid
      expect(format.errors[:due_date_pattern]).to eq([ "Datas sem ano precisam do padrão de vencimento" ])
    end

    it "does not require due_date_pattern when line_pattern uses a full date group" do
      format = build(:import_format, :pdf,
        line_pattern: '(?<date>\d{2}/\d{2}/\d{4})\s+(?<description>.+?)\s+(?<amount>\d+,\d{2})',
        due_date_pattern: "")

      expect(format).to be_valid
    end

    it "requires the year group in due_date_pattern" do
      format = build(:import_format, :pdf, due_date_pattern: '(?<day>\d{2})/(?<month>\d{2})')

      expect(format).not_to be_valid
      expect(format.errors[:due_date_pattern]).to eq([ "O padrão de vencimento precisa do grupo year" ])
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
