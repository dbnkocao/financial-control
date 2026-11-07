# Loaded by `require "simplecov"`; coverage starts in spec/spec_helper.rb.
SimpleCov.configure do
  load_profile "rails"
  enable_coverage :branch
  skip "/spec/"
  group "Services", "app/services"
  group "Telemetry", "engines/telemetry"
  # Only CI's unit job runs the whole non-system suite; partial local runs would always fail it.
  minimum_coverage line: 98, branch: 93 if ENV["CI"]
end
