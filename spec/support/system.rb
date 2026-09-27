Capybara.register_driver(:playwright) do |app|
  Capybara::Playwright::Driver.new(app, browser_type: :chromium, headless: true, playwright_cli_executable_path: "playwright")
end

Capybara.server = :puma, { Silent: true }

RSpec.configure do |config|
  config.include ActiveJob::TestHelper, type: :system

  config.before(:each, type: :system) do
    driven_by :playwright
  end
end
