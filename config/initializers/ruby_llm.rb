# The model that proposes an ImportFormat only comes from app configuration
# (Key decision 7, .design/formato-com-ia.md). Without IMPORT_FORMAT_AI_MODEL the
# "Nova conta com IA" option stays hidden.
Rails.application.config.x.import_format_ai.model = ENV["IMPORT_FORMAT_AI_MODEL"].presence
Rails.application.config.x.import_format_ai.provider = ENV["IMPORT_FORMAT_AI_PROVIDER"].presence

RubyLLM.configure do |config|
  api_key = ->(name) { Rails.application.credentials.dig(:ruby_llm, name) || ENV[name.to_s.upcase] }

  config.openai_api_key = api_key.(:openai_api_key)
  config.anthropic_api_key = api_key.(:anthropic_api_key)
  config.gemini_api_key = api_key.(:gemini_api_key)
  config.deepseek_api_key = api_key.(:deepseek_api_key)
  # DeepSeek Chat Completions drops with_schema to plain json_object mode; Responses enforces the schema.
  config.deepseek_protocol = :responses
  config.openrouter_api_key = api_key.(:openrouter_api_key)
  config.mistral_api_key = api_key.(:mistral_api_key)
  config.ollama_api_base = ENV["OLLAMA_API_BASE"].presence || "http://localhost:11434/v1"
  config.logger = Rails.logger
end
