class ImportFormats::Generation
  class Failed < StandardError; end
  class Exhausted < Failed; end
  class Rejected < StandardError; end

  class Mismatch < Rejected
    attr_reader :generated

    def initialize(message, generated:)
      super(message)
      @generated = generated
    end
  end

  Generated = Data.define(:import_format, :result)

  MAX_ATTEMPTS = 3
  MAX_ROUNDS = 3
  MAX_TEXT_BYTES = 30.kilobytes
  EVENT = "import_format_generation.attempt".freeze
  UNEXPECTED_RESPONSE = "Resposta do modelo fora do formato esperado".freeze
  SHARED_FIELDS = %i[date_format amount_format sign].freeze
  ENUM_FIELDS = { amount_format: ImportFormat.amount_formats.keys, sign: ImportFormat.signs.keys }.freeze
  PROVIDER_ERRORS = [
    RubyLLM::ConfigurationError, RubyLLM::ModelNotFoundError, RubyLLM::UnauthorizedError,
    RubyLLM::ForbiddenError, RubyLLM::PaymentRequiredError, RubyLLM::ContextLengthExceededError
  ].freeze

  def self.available? = Rails.configuration.x.import_format_ai.model.present?

  def initialize(import, chat: nil)
    @import = import
    @chat = chat
  end

  def call
    import.file.open do |file|
      @path = file.path
      generate_in_rounds
    end
  end

  private
    attr_reader :import, :path

    # When every attempt of a conversation is rejected, the generation starts over in a new
    # conversation, so a model stuck on a wrong idea gets a clean start.
    def generate_in_rounds
      @round = 1

      begin
        generate
      rescue Exhausted => error
        raise Failed, error.message if @round == MAX_ROUNDS

        @round += 1
        @configured_chat = nil
        retry
      end
    end

    # A total mismatch is retried, but when no attempt matches the printed total the last
    # mismatched format is kept: the import shows the difference as a warning.
    def generate
      attempt = 1
      message = file_message
      fallback = nil

      begin
        response = ask(message, attempt)
        generated = accept(response)
        notify(attempt:, result: "accepted", error: nil, response:)
        generated
      rescue Rejected => rejection
        fallback = rejection.generated if rejection.is_a?(Mismatch)
        last_attempt = attempt == MAX_ATTEMPTS
        accepted = last_attempt && rejection.is_a?(Mismatch)
        notify(attempt:, result: accepted ? "accepted" : "rejected", error: rejection.message, response:)

        if last_attempt
          fallback or raise Exhausted, rejection.message
        else
          attempt += 1
          message = retry_message(rejection.message)
          retry
        end
      end
    end

    def ask(message, attempt)
      chat.ask(message)
    rescue *PROVIDER_ERRORS => error
      failure = "Não foi possível usar o modelo #{model}: #{error.message}"
      notify(attempt:, result: "provider_error", error: failure, response: nil)
      raise Failed, failure
    end

    def accept(response)
      import_format = ImportFormat.new(attributes_from(response).merge(user: import.user, file_type:, name: format_name))
      check_validations(import_format)
      result = read(import_format)
      check_result(import_format, result)
      generated = Generated.new(import_format:, result:)
      check_total(generated)

      generated
    end

    def attributes_from(response)
      attributes = response.parsed

      if attributes.is_a?(Hash)
        attributes.slice(*fields.map(&:to_s))
      else
        raise Rejected, UNEXPECTED_RESPONSE
      end
    rescue JSON::ParserError, TypeError
      raise Rejected, UNEXPECTED_RESPONSE
    end

    def check_validations(import_format)
      import_format.valid?
      messages = import_format.errors.reject { it.attribute == :name }.map(&:full_message)

      raise Rejected, messages.join("; ") if messages.any?
    end

    def read(import_format)
      Importers.for(import_format).call(path)
    rescue Importers::UnrecognizedFile, Importers::UnreadableLine, Regexp::TimeoutError => error
      raise Rejected, Importers::FailureMessage.for(error, format_name: import.new_account_name)
    end

    def check_result(import_format, result)
      if result.rows.empty?
        raise Rejected, "Nenhuma transação encontrada no arquivo"
      elsif import_format.pdf? && result.printed_total_cents.nil?
        raise Rejected, "O formato precisa do padrão de total da fatura"
      end
    end

    def check_total(generated)
      result = generated.result

      if result.mismatch_cents
        message = "Total lido #{currency(result.parsed_total_cents)} difere do impresso #{currency(result.printed_total_cents)}"
        raise Mismatch.new(message, generated:)
      end
    end

    def currency(cents) = ActiveSupport::NumberHelper.number_to_currency(cents.to_d / 100, locale: :"pt-BR")

    # A deleted account keeps its import format, so the account name may already belong to one.
    def format_name
      @format_name ||= begin
        taken = import.user.import_formats.pluck(Arel.sql("lower(name)")).to_set
        name = import.new_account_name
        suffix = 1
        name = "#{import.new_account_name} #{suffix += 1}" while taken.include?(name.downcase)
        name
      end
    end

    # Token counts go under "usage": filter_parameters masks any payload key containing "token".
    def notify(attempt:, result:, error:, response:)
      Rails.event.notify(EVENT,
        model:, round: @round, attempt:, result:, error:,
        usage: { input: response&.tokens&.input, output: response&.tokens&.output })
    end

    def chat
      @configured_chat ||= (@chat || new_chat).with_instructions(instructions).with_schema(schema)
    end

    def new_chat
      provider = settings.provider

      RubyLLM.chat(model:, provider: provider&.to_sym, assume_model_exists: provider.present?)
    end

    def model = settings.model

    def settings = Rails.configuration.x.import_format_ai

    def file_type = import.file.filename.extension_without_delimiter.downcase

    def fields
      if file_type == "csv"
        ImportFormat::CSV_ONLY_FIELDS + SHARED_FIELDS
      else
        ImportFormat::PDF_ONLY_FIELDS + SHARED_FIELDS
      end
    end

    def schema
      {
        name: "import_format",
        schema: {
          type: "object",
          properties: fields.index_with { |field| property_for(field) },
          required: fields,
          additionalProperties: false
        }
      }
    end

    def property_for(field)
      if ENUM_FIELDS.key?(field)
        { type: "string", enum: ENUM_FIELDS.fetch(field) }
      else
        { type: [ "string", "null" ] }
      end
    end

    def file_message
      "Arquivo #{import.file.filename} (#{file_type}):\n\n#{file_text}"
    end

    def file_text
      text = file_type == "pdf" ? PdfText.call(path) : File.read(path)
      text.byteslice(0, MAX_TEXT_BYTES).scrub("")
    rescue Importers::UnrecognizedFile => error
      raise Failed, Importers::FailureMessage.for(error, format_name: import.new_account_name)
    end

    def retry_message(error)
      "O formato proposto falhou: #{error}\nCorrija e responda de novo com o formato completo."
    end

    def instructions
      <<~TEXT
        Você cria um formato de importação para um app de controle de gastos. O formato descreve como ler um arquivo #{file_type.upcase} de um banco: nomes de colunas, expressões regulares do Ruby e opções de leitura. O app lê o arquivo com o formato; você não lista transações.

        Responda só com os campos do schema. Use null num campo opcional que não se aplica.

        Campos:
        #{fields.map { |field| "- #{field}: #{field_description(field)}" }.join("\n")}

        #{rules}

        Formatos que já funcionam, como exemplo:
        #{examples}
      TEXT
    end

    def field_description(field)
      hint = I18n.t("import_formats.hints.#{field}", locale: :"pt-BR")

      case field
      when :amount_format
        "#{hint} Valores: #{ImportFormat.amount_formats.keys.map { "#{it} (#{I18n.t("import_formats.amount_formats.#{it}", locale: :"pt-BR")})" }.join(", ")}."
      when :sign
        "#{hint} Valores: #{ImportFormat.signs.keys.map { "#{it} (#{I18n.t("import_formats.signs.#{it}", locale: :"pt-BR")})" }.join(", ")}."
      else
        hint
      end
    end

    def rules
      if file_type == "csv"
        <<~TEXT.strip
          Regras de leitura do CSV:
          - csv_header é a primeira linha do arquivo, exatamente igual (colunas separadas por vírgula).
          - Toda linha precisa de data, valor e descrição; date_format segue o strftime do Ruby.
          - No resultado, gasto é negativo e entrada é positiva. Use sign negate só se o arquivo traz gastos positivos.
        TEXT
      else
        <<~TEXT.strip
          Regras de leitura do PDF (o texto acima é a saída de pdftotext -layout):
          - Se section_pattern existir, só as linhas depois da primeira que casa com ele são lidas.
          - candidate_pattern escolhe as linhas de transação; cada linha escolhida precisa casar com line_pattern, senão a leitura falha.
          - line_pattern tem os grupos nomeados description e amount, e date (lido com date_format) ou day e month (mês com 2 dígitos ou JAN..DEZ, ano vindo do vencimento).
          - O grupo opcional credit, quando casa, torna o valor positivo (pagamento, estorno).
          - due_date_pattern e printed_total_pattern são aplicados ao texto inteiro. due_date_pattern tem os grupos day, month e year. printed_total_pattern tem o grupo amount com o total da fatura.
          - O total conferido é a soma dos gastos (valores negativos depois de sign), sem as linhas que começam com total_excluded_prefix. Ele deve ser igual ao total impresso.
          - Gasto é negativo e entrada é positiva no resultado. Numa fatura, compras costumam vir positivas: use sign negate.
          - Cada transação é uma linha própria do arquivo; não use linhas de subtotal, resumo ou saldo como transação.
          - Escreva regex que casem com o texto exato, incluindo espaços e símbolos como R$.
        TEXT
      end
    end

    def examples
      DefaultImportFormats::DEFINITIONS.filter_map do |name, definition|
        if definition[:file_type] == file_type
          "#{name}: #{definition.except(:file_type).to_json}"
        end
      end.join("\n")
    end
end
