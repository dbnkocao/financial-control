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

  # Constant names, not classes, so each importer loads only when its kind is used.
  BY_KIND = { "nubank_checking" => :NubankChecking, "nubank_card" => :NubankCard, "xp_card" => :XpCard }.freeze

  def self.for(kind) = const_get(BY_KIND.fetch(kind)).new
end
