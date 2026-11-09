# The Playwright suite in e2e/ resets the database and builds records through
# POST /__e2e__/command. The endpoint runs the Ruby files in e2e/app_commands,
# so it only exists on the test server started with E2E=1.
if defined?(CypressOnRails)
  CypressOnRails.configure do |c|
    c.api_prefix = ""
    c.install_folder = Rails.root.join("e2e").to_s
    c.use_middleware = Rails.env.test? && ENV["E2E"].present?
    c.logger = Rails.logger
  end
end
