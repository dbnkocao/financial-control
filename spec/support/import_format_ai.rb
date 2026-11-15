# Examples tagged :ai_model run with an import format AI model configured,
# like a developer who set IMPORT_FORMAT_AI_MODEL. Untagged examples run without one,
# even when the developer's .env sets a real model.
RSpec.configure do |config|
  config.around do |example|
    settings = Rails.configuration.x.import_format_ai
    original = [ settings.model, settings.provider ]
    settings.provider = nil
    settings.model =
      case example.metadata[:ai_model]
      when nil, false then nil
      when true then "modelo-de-teste"
      else example.metadata[:ai_model]
      end
    example.run
  ensure
    settings.model, settings.provider = original
  end
end
