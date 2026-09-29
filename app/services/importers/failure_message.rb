module Importers::FailureMessage
  def self.for(error, format_name:)
    case error
    when Importers::UnrecognizedFile
      "Arquivo não reconhecido como #{format_name}"
    when Importers::UnreadableLine
      "Linha #{error.line_number} não pôde ser lida: #{error.text.truncate(80)}"
    when Regexp::TimeoutError
      "Padrão do formato demorou demais para ler o arquivo"
    end
  end
end
