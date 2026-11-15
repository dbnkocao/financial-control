require "rails_helper"

RSpec.describe "config/initializers/ruby_llm.rb" do
  around do |example|
    original = Rails.configuration.x.import_format_ai.dup
    example.run
  ensure
    Rails.configuration.x.import_format_ai = original
  end

  def load_initializer(env)
    stub_const("ENV", ENV.to_h.merge(env))
    load Rails.root.join("config/initializers/ruby_llm.rb")
  end

  it "reads the model and the provider from IMPORT_FORMAT_AI_MODEL and IMPORT_FORMAT_AI_PROVIDER" do
    load_initializer("IMPORT_FORMAT_AI_MODEL" => "qwen3:8b", "IMPORT_FORMAT_AI_PROVIDER" => "ollama")

    expect(Rails.configuration.x.import_format_ai.model).to eq("qwen3:8b")
    expect(Rails.configuration.x.import_format_ai.provider).to eq("ollama")
  end

  it "leaves model and provider nil when the variables are blank" do
    load_initializer("IMPORT_FORMAT_AI_MODEL" => "", "IMPORT_FORMAT_AI_PROVIDER" => "")

    expect(Rails.configuration.x.import_format_ai.model).to be_nil
    expect(Rails.configuration.x.import_format_ai.provider).to be_nil
  end

  it "sends DeepSeek requests through the Responses protocol so the schema is enforced" do
    config = RubyLLM.config.dup.tap { it.deepseek_api_key = "sk-teste" }
    provider = RubyLLM::Providers::DeepSeek.new(config)

    expect(provider.protocol_for(nil)).to eq(RubyLLM::Providers::DeepSeek::Responses)
  end
end
