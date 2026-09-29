module Importers
  class Error < StandardError; end
  class UnrecognizedFile < Error; end

  class UnreadableLine < Error
    attr_reader :line_number, :text

    def initialize(line_number:, text:)
      @line_number = line_number
      @text = text
      super("Line #{line_number}: #{text}")
    end
  end

  def self.for(import_format)
    if import_format.csv?
      Csv.new(import_format)
    else
      Pdf.new(import_format, pdf_text: PdfText)
    end
  end
end
