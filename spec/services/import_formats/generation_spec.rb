require "rails_helper"

RSpec.describe ImportFormats::Generation, :ai_model do
  class FakeChat
    attr_reader :instructions, :schema, :messages

    def initialize(*replies)
      @replies = replies
      @messages = []
    end

    def with_instructions(text)
      @instructions = text
      self
    end

    def with_schema(schema)
      @schema = schema
      self
    end

    def ask(message)
      @messages << message
      reply = @replies.shift or raise "FakeChat got more calls than scripted replies"
      reply.is_a?(Exception) ? raise(reply) : reply
    end
  end

  let(:user) { create(:user) }

  def import_for(fixture, name: "Banco Novo", io: nil)
    import = create(:import, :with_new_account, user:, new_account_name: name)
    import.file.attach(io: io || file_fixture(fixture).open, filename: fixture)
    import
  end

  def reply(content, input: 1200, output: 300)
    RubyLLM::Message.new(role: :assistant, content: content.is_a?(String) ? content : content.to_json, input_tokens: input, output_tokens: output)
  end

  def default_format(name) = DefaultImportFormats::DEFINITIONS.fetch(name).except(:file_type)

  def generate(import, chat) = described_class.new(import, chat:).call

  def default_result(name, fixture)
    Importers.for(ImportFormat.new(DefaultImportFormats::DEFINITIONS.fetch(name))).call(file_fixture(fixture).to_s)
  end

  describe ".available?" do
    it "is true only when a model is configured" do
      expect(described_class.available?).to be(true)
    end

    it "is false without a model", ai_model: nil do
      expect(described_class.available?).to be(false)
    end
  end

  describe "an accepted format" do
    {
      "Conta Nubank" => "nubank_checking.csv",
      "Cartão Nubank" => "nubank_card.pdf",
      "Cartão XP" => "xp_card.pdf"
    }.each do |name, fixture|
      it "returns the unsaved #{name} format with the same rows and totals as the default format for #{fixture}" do
        chat = FakeChat.new(reply(default_format(name)))

        generated = generate(import_for(fixture), chat)

        expected = default_result(name, fixture)
        expect(generated.import_format).to be_new_record
        expect(generated.import_format).to have_attributes(DefaultImportFormats::DEFINITIONS.fetch(name).merge(name: "Banco Novo", user:))
        expect(generated.result.rows).to eq(expected.rows)
        expect(generated.result.statement_due_on).to eq(expected.statement_due_on)
        expect([ generated.result.parsed_total_cents, generated.result.printed_total_cents ])
          .to eq([ expected.parsed_total_cents, expected.printed_total_cents ])
        expect(chat.messages.size).to eq(1)
        expect(ImportFormat.count).to eq(0)
      end
    end

    it "takes file_type from the extension and name from new_account_name, ignoring them and unknown keys in the reply" do
      chat = FakeChat.new(reply(default_format("Conta Nubank").merge(file_type: "pdf", name: "Outro", user_id: 999, extra: "x")))

      generated = generate(import_for("nubank_checking.csv", name: "Banco Inter"), chat)

      expect(generated.import_format).to have_attributes(file_type: "csv", name: "Banco Inter", user_id: user.id)
    end
  end

  describe "the request to the model" do
    it "asks for only the CSV vocabulary, with amount_format and sign restricted to the enums" do
      chat = FakeChat.new(reply(default_format("Conta Nubank")))

      generate(import_for("nubank_checking.csv"), chat)

      schema = chat.schema.fetch(:schema)
      fields = %i[csv_header date_column amount_column description_column identifier_column date_format amount_format sign]
      expect(schema.fetch(:properties).keys).to match_array(fields)
      expect(schema.fetch(:required)).to match_array(fields)
      expect(schema.fetch(:additionalProperties)).to be(false)
      expect(schema.dig(:properties, :amount_format)).to eq(type: "string", enum: %w[decimal_point decimal_comma])
      expect(schema.dig(:properties, :sign)).to eq(type: "string", enum: %w[as_is negate])
    end

    it "asks for only the PDF vocabulary" do
      chat = FakeChat.new(reply(default_format("Cartão XP")))

      generate(import_for("xp_card.pdf"), chat)

      expect(chat.schema.dig(:schema, :properties).keys).to match_array(%i[
        identification_text due_date_pattern section_pattern candidate_pattern line_pattern
        credit_marker_pattern printed_total_pattern total_excluded_prefix date_format amount_format sign
      ])
    end

    it "sends the PDF text extracted by PdfText and the raw CSV content" do
      pdf_chat = FakeChat.new(reply(default_format("Cartão XP")))
      csv_chat = FakeChat.new(reply(default_format("Conta Nubank")))

      generate(import_for("xp_card.pdf"), pdf_chat)
      generate(import_for("nubank_checking.csv", name: "Outro Banco"), csv_chat)

      expect(pdf_chat.messages.first).to include(PdfText.call(file_fixture("xp_card.pdf").to_s))
      expect(csv_chat.messages.first).to include(file_fixture("nubank_checking.csv").read)
    end

    it "sends exactly the first 30 KB of a bigger file, dropping a character cut in half, and still reads the whole file" do
      header = "Data,Valor,Identificador,Descrição\n"
      lines = Array.new(1000) { |index| "01/09/2026,-10.00,id-#{index},Compra número #{index} com descrição ççç\n" }
      csv = (0..3).lazy.map { |pad| header + "01/09/2026,-1.00,pad,Ajuste#{"x" * pad}\n" + lines.join }
        .find { !it.byteslice(0, 30.kilobytes).valid_encoding? }
      chat = FakeChat.new(reply(default_format("Conta Nubank")))

      generated = generate(import_for("grande.csv", io: StringIO.new(csv)), chat)

      sent = chat.messages.first
      cut = csv.byteslice(0, 30.kilobytes).scrub("")
      expect(cut.bytesize).to eq(30.kilobytes - 1)
      expect(sent).to end_with("\n\n#{cut}")
      expect(sent).to be_valid_encoding
      expect(generated.result.rows.size).to eq(1001)
    end

    it "keeps the same conversation across retries of the default chat" do
      chat = FakeChat.new(reply("não sei"), reply(default_format("Conta Nubank")))
      allow(RubyLLM).to receive(:chat).and_return(chat)

      described_class.new(import_for("nubank_checking.csv")).call

      expect(RubyLLM).to have_received(:chat).once
      expect(chat.messages.size).to eq(2)
    end

    it "describes the vocabulary with the format screen hints and the default formats of the same file type" do
      chat = FakeChat.new(reply(default_format("Cartão XP")))

      generate(import_for("xp_card.pdf"), chat)

      expect(chat.instructions).to include("- line_pattern: Expressão regular com os grupos description, amount e date (ou day e month).")
      expect(chat.instructions).to include("- printed_total_pattern: Expressão regular que captura o total impresso no arquivo.")
      expect(chat.instructions).to include("Cartão XP: #{default_format("Cartão XP").to_json}")
      expect(chat.instructions).to include("Cartão Nubank: #{default_format("Cartão Nubank").to_json}")
      expect(chat.instructions).not_to include("Conta Nubank:")
      expect(chat.instructions).not_to include("csv_header")
    end

    it "builds the chat with the configured model, and with the provider and assume_model_exists only when the provider is set" do
      allow(RubyLLM).to receive(:chat).and_return(FakeChat.new(reply(default_format("Conta Nubank"))), FakeChat.new(reply(default_format("Conta Nubank"))))

      described_class.new(import_for("nubank_checking.csv")).call
      expect(RubyLLM).to have_received(:chat).with(model: "modelo-de-teste", provider: nil, assume_model_exists: false)

      Rails.configuration.x.import_format_ai.provider = "ollama"
      described_class.new(import_for("nubank_checking.csv", name: "Outro Banco")).call
      expect(RubyLLM).to have_received(:chat).with(model: "modelo-de-teste", provider: :ollama, assume_model_exists: true)
    end
  end

  describe "a failed attempt" do
    def failure_after_all_rounds(fixture, replies)
      chat = FakeChat.new(*replies)
      error = begin
        generate(import_for(fixture), chat)
        nil
      rescue described_class::Failed => failed
        failed
      end
      [ error&.message, chat ]
    end

    def rejected_message(fixture, content)
      message, = failure_after_all_rounds(fixture, Array.new(9) { reply(content) })
      message
    end

    it "rejects a reply that is not a JSON object" do
      expect(rejected_message("nubank_checking.csv", "não sei")).to eq("Resposta do modelo fora do formato esperado")
      expect(rejected_message("nubank_checking.csv", "[1, 2]")).to eq("Resposta do modelo fora do formato esperado")
    end

    it "rejects values outside the enums with the validation messages" do
      message = rejected_message("nubank_checking.csv", default_format("Conta Nubank").merge(sign: "flip", amount_format: "comma"))

      expect(message).to eq("Formato do valor não está incluído na lista; Sinal não está incluído na lista")
    end

    it "rejects a regex that does not compile or lacks a required group, with the ImportFormat validation messages" do
      broken = default_format("Cartão XP").merge(candidate_pattern: "(", line_pattern: '\A(?<date>\S+)\s+(?<description>.+)\z')

      message = rejected_message("xp_card.pdf", broken)

      expect(message).to eq("Padrão de candidatas end pattern with unmatched parenthesis: /(/; Padrão da linha O padrão da linha precisa do grupo amount")
    end

    it "names the format with the next free number when a format, kept from a deleted account, has the name" do
      import = import_for("nubank_checking.csv", name: "Banco Já Existe")
      create(:import_format, :csv, user:, name: "Banco Já Existe")
      create(:import_format, :csv, user:, name: "banco já existe 2")
      chat = FakeChat.new(reply(default_format("Conta Nubank")))

      generated = generate(import, chat)

      expect(generated.import_format.name).to eq("Banco Já Existe 3")
      expect(generated.import_format).to be_valid
    end

    it "keeps the account name for the format when only another user has a format with it" do
      import = import_for("nubank_checking.csv", name: "Banco Já Existe")
      create(:import_format, :csv, user: create(:user), name: "Banco Já Existe")
      chat = FakeChat.new(reply(default_format("Conta Nubank")))

      expect(generate(import, chat).import_format.name).to eq("Banco Já Existe")
    end

    it "rejects an unrecognized file with the Importers::FailureMessage text for the requested name" do
      message = rejected_message("nubank_checking.csv", default_format("Conta Nubank").merge(csv_header: "Outra,Coisa"))

      expect(message).to eq("Arquivo não reconhecido como Banco Novo")
    end

    it "rejects an unreadable line with the Importers::FailureMessage text" do
      message = rejected_message("nubank_checking.csv", default_format("Conta Nubank").merge(date_format: "%Y-%m-%d"))

      expect(message).to start_with("Linha 2 não pôde ser lida: ")
    end

    it "rejects a pattern that times out with the Importers::FailureMessage text" do
      allow(Importers).to receive(:for).and_return(->(_path) { raise Regexp::TimeoutError })

      message = rejected_message("nubank_checking.csv", default_format("Conta Nubank"))

      expect(message).to eq("Padrão do formato demorou demais para ler o arquivo")
    end

    it "rejects a PDF format without a printed total pattern, or one that finds no total" do
      without = default_format("Cartão XP").merge(printed_total_pattern: nil)
      not_found = default_format("Cartão XP").merge(printed_total_pattern: 'Total inexistente (?<amount>\d+,\d{2})')

      expect(rejected_message("xp_card.pdf", without)).to eq("O formato precisa do padrão de total da fatura")
      expect(rejected_message("xp_card.pdf", not_found)).to eq("O formato precisa do padrão de total da fatura")
    end

    describe "a total that differs from the printed one" do
      let(:mismatched) { default_format("Cartão Nubank").merge(total_excluded_prefix: nil) }

      it "sends the difference to the next call and accepts a later format that matches the total" do
        chat = FakeChat.new(reply(mismatched), reply(default_format("Cartão Nubank")))

        generated = generate(import_for("nubank_card.pdf"), chat)

        expect(chat.messages.size).to eq(2)
        expect(chat.messages.second).to include("Total lido R$ 370,15 difere do impresso R$ 367,56")
        expect(generated.result.mismatch_cents).to be_nil
      end

      it "accepts the last mismatched format after three calls, leaving the difference on the result" do
        chat = FakeChat.new(*Array.new(3) { reply(mismatched) })

        generated = generate(import_for("nubank_card.pdf"), chat)

        expect(chat.messages.size).to eq(3)
        expect(generated.result.mismatch_cents).to eq(36756 - 37015)
      end

      it "keeps a mismatched format when the later calls fail for another reason" do
        chat = FakeChat.new(reply(mismatched), reply("não sei"), reply("não sei"))

        generated = generate(import_for("nubank_card.pdf"), chat)

        expect(chat.messages.size).to eq(3)
        expect(generated.import_format.total_excluded_prefix).to be_nil
        expect(generated.result.mismatch_cents).to eq(36756 - 37015)
      end
    end

    it "rejects a file with no rows" do
      import = import_for("vazio.csv", io: StringIO.new("Data,Valor,Identificador,Descrição\n"))
      chat = FakeChat.new(*Array.new(9) { reply(default_format("Conta Nubank")) })

      expect { generate(import, chat) }.to raise_error(described_class::Failed, "Nenhuma transação encontrada no arquivo")
    end

    it "sends the failure to the next call in the same conversation and accepts a later valid reply" do
      chat = FakeChat.new(reply("não sei"), reply(default_format("Conta Nubank")))

      generated = generate(import_for("nubank_checking.csv"), chat)

      expect(chat.messages.size).to eq(2)
      expect(chat.messages.second).to include("Resposta do modelo fora do formato esperado")
      expect(chat.messages.second).not_to include("Data,Valor,Identificador,Descrição")
      expect(generated.import_format.csv_header).to eq("Data,Valor,Identificador,Descrição")
    end

    it "starts over in a new conversation after three rejected calls and accepts a valid reply there" do
      chat = FakeChat.new(*Array.new(3) { reply("não sei") }, reply(default_format("Conta Nubank")))

      generated = generate(import_for("nubank_checking.csv"), chat)

      expect(chat.messages.size).to eq(4)
      expect(chat.messages.fourth).to eq(chat.messages.first)
      expect(chat.messages.fourth).to include("Data,Valor,Identificador,Descrição")
      expect(generated.import_format.csv_header).to eq("Data,Valor,Identificador,Descrição")
    end

    it "stops after three rounds of three calls with the message of the last failure" do
      replies = Array.new(8) { reply("não sei") } + [
        reply(default_format("Conta Nubank").merge(csv_header: "Outra,Coisa")),
        reply(default_format("Conta Nubank"))
      ]

      message, chat = failure_after_all_rounds("nubank_checking.csv", replies)

      expect(message).to eq("Arquivo não reconhecido como Banco Novo")
      expect(chat.messages.size).to eq(9)
      expect(chat.messages.values_at(0, 3, 6)).to all(start_with("Arquivo nubank_checking.csv (csv):"))
      expect(chat.messages.values_at(1, 2, 4, 5, 7, 8)).to all(start_with("O formato proposto falhou:"))
    end
  end

  describe "a provider error" do
    [
      RubyLLM::ConfigurationError.new("Missing configuration for OpenAI: openai_api_key"),
      RubyLLM::ModelNotFoundError.new("Unknown model: modelo-de-teste"),
      RubyLLM::UnauthorizedError.new("Invalid API key"),
      RubyLLM::ForbiddenError.new("Forbidden"),
      RubyLLM::PaymentRequiredError.new("Credit balance is too low"),
      RubyLLM::ContextLengthExceededError.new("Context length exceeded")
    ].each do |error|
      it "stops at once on #{error.class} without another call" do
        chat = FakeChat.new(error, reply(default_format("Conta Nubank")))

        expect { generate(import_for("nubank_checking.csv"), chat) }
          .to raise_error(described_class::Failed, "Não foi possível usar o modelo modelo-de-teste: #{error.message}")
        expect(chat.messages.size).to eq(1)
      end
    end

    it "does not catch other provider errors" do
      chat = FakeChat.new(RubyLLM::ServerError.new("boom"))

      expect { generate(import_for("nubank_checking.csv"), chat) }.to raise_error(RubyLLM::ServerError)
    end
  end

  describe "telemetry", :telemetry do
    def attempts = telemetry_lines("import_format_generation.attempt").map { it["payload"] }

    it "emits one event per call with model, attempt, result, error and token usage" do
      chat = FakeChat.new(reply("não sei", input: 900, output: 12), reply(default_format("Conta Nubank"), input: 1500, output: 210))

      generate(import_for("nubank_checking.csv"), chat)

      expect(attempts).to eq([
        { "model" => "modelo-de-teste", "round" => 1, "attempt" => 1, "result" => "rejected", "error" => "Resposta do modelo fora do formato esperado", "usage" => { "input" => 900, "output" => 12 } },
        { "model" => "modelo-de-teste", "round" => 1, "attempt" => 2, "result" => "accepted", "error" => nil, "usage" => { "input" => 1500, "output" => 210 } }
      ])
    end

    it "emits rejected for a total mismatch with attempts left, and accepted for one kept on the last attempt" do
      mismatched = default_format("Cartão Nubank").merge(total_excluded_prefix: nil)
      chat = FakeChat.new(*Array.new(3) { reply(mismatched) })

      generate(import_for("nubank_card.pdf"), chat)

      expect(attempts.map { it.values_at("attempt", "result", "error") }).to eq([
        [ 1, "rejected", "Total lido R$ 370,15 difere do impresso R$ 367,56" ],
        [ 2, "rejected", "Total lido R$ 370,15 difere do impresso R$ 367,56" ],
        [ 3, "accepted", "Total lido R$ 370,15 difere do impresso R$ 367,56" ]
      ])
    end

    it "emits the round of each call when the generation starts over" do
      chat = FakeChat.new(*Array.new(3) { reply("não sei") }, reply(default_format("Conta Nubank")))

      generate(import_for("nubank_checking.csv"), chat)

      expect(attempts.map { it.values_at("round", "attempt", "result") }).to eq([
        [ 1, 1, "rejected" ], [ 1, 2, "rejected" ], [ 1, 3, "rejected" ], [ 2, 1, "accepted" ]
      ])
    end

    it "emits a provider_error event without tokens" do
      chat = FakeChat.new(RubyLLM::UnauthorizedError.new("Invalid API key"))

      expect { generate(import_for("nubank_checking.csv"), chat) }.to raise_error(described_class::Failed)

      expect(attempts).to eq([
        { "model" => "modelo-de-teste", "round" => 1, "attempt" => 1, "result" => "provider_error",
          "error" => "Não foi possível usar o modelo modelo-de-teste: Invalid API key", "usage" => { "input" => nil, "output" => nil } }
      ])
    end

    it "emits nil tokens when the provider does not report them" do
      chat = FakeChat.new(reply(default_format("Conta Nubank"), input: nil, output: nil))

      generate(import_for("nubank_checking.csv"), chat)

      expect(attempts.sole.fetch("usage")).to eq("input" => nil, "output" => nil)
    end
  end
end
