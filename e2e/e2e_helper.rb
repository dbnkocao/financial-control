# Loaded once before the first e2e command runs.
require "factory_bot_rails"
require "cypress_on_rails/smart_factory_wrapper"

CypressOnRails::SmartFactoryWrapper.configure(
  always_reload: false,
  factory: FactoryBot,
  files: [ Rails.root.join("spec", "factories", "**", "*.rb") ]
)
