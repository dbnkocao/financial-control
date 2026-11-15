# Examples tagged :ai_model run with an import format AI model configured,
# like a developer who set IMPORT_FORMAT_AI_MODEL. Untagged examples run without one.
RSpec.configure do |config|
  config.around(:each, :ai_model) do |example|
    settings = Rails.configuration.x.import_format_ai
    original = [ settings.model, settings.provider ]
    settings.model = example.metadata[:ai_model] == true ? "modelo-de-teste" : example.metadata[:ai_model]
    example.run
  ensure
    settings.model, settings.provider = original
  end
end
