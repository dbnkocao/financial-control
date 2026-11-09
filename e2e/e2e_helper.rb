# Loaded once before the first e2e command runs.
require "factory_bot_rails"
require "cypress_on_rails/smart_factory_wrapper"

CypressOnRails::SmartFactoryWrapper.configure(
  always_reload: false,
  factory: FactoryBot,
  files: [ Rails.root.join("spec", "factories", "**", "*.rb") ]
)

# Scenarios in app_commands/scenarios call create(:user) like the RSpec specs do.
CypressOnRails::CommandExecutor.singleton_class.include(FactoryBot::Syntax::Methods)

module E2eData
  # A user with one account and one import: the base of most scenarios.
  def self.ledger(user = FactoryBot.create(:user))
    account = FactoryBot.create(:account, user: user)
    [ user, account, FactoryBot.create(:import, account: account) ]
  end
end
