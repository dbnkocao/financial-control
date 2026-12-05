source "https://rubygems.org"

# Bundle edge Rails instead: gem "rails", github: "rails/rails", branch: "main"
gem "rails", "~> 8.1.4"
# The modern asset pipeline for Rails [https://github.com/rails/propshaft]
gem "propshaft"
# Use sqlite3 as the database for Active Record
gem "sqlite3", ">= 2.1"
# Use the Puma web server [https://github.com/puma/puma]
gem "puma", ">= 5.0"
# Use JavaScript with ESM import maps [https://github.com/rails/importmap-rails]
gem "importmap-rails"
# Hotwire's SPA-like page accelerator [https://turbo.hotwired.dev]
gem "turbo-rails"
# Hotwire's modest JavaScript framework [https://stimulus.hotwired.dev]
gem "stimulus-rails"
# Build JSON APIs with ease [https://github.com/rails/jbuilder]
gem "jbuilder"
# Pagination for every listing [https://github.com/kaminari/kaminari]
gem "kaminari"

# Use Active Model has_secure_password [https://guides.rubyonrails.org/active_model_basics.html#securepassword]
gem "bcrypt", "~> 3.1.7"

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem "tzinfo-data", platforms: %i[ windows jruby ]

# Use the database-backed adapters for Rails.cache, Active Job, and Action Cable
gem "solid_cache"
gem "solid_queue"
gem "solid_cable"

# Web dashboard for Solid Queue (development only, mounted in config/routes.rb)
gem "mission_control-jobs"

# Reduces boot times through caching; required in config/boot.rb
gem "bootsnap", require: false

# Deploy this application anywhere as a Docker container [https://kamal-deploy.org]
gem "kamal", require: false

# Add HTTP asset caching/compression and X-Sendfile acceleration to Puma [https://github.com/basecamp/thruster/]
gem "thruster", require: false

# Use Active Storage variants [https://guides.rubyonrails.org/active_storage_overview.html#transforming-images]
gem "image_processing", "~> 2.2"

# Reads the Nubank checking statement; no longer a default gem since Ruby 3.4.
gem "csv"

# Proposes an ImportFormat from an uploaded file (ImportFormats::Generation)
gem "ruby_llm", "2.2.3"

group :development, :test do
  # See https://guides.rubyonrails.org/debugging_rails_applications.html#debugging-with-the-debug-gem
  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"

  # Audits gems for known security defects (use config/bundler-audit.yml to ignore issues)
  gem "bundler-audit", require: false

  # Static analysis for security vulnerabilities [https://brakemanscanner.org/]
  gem "brakeman", require: false

  # Omakase Ruby styling [https://github.com/rails/rubocop-rails-omakase/]
  gem "rubocop-rails-omakase", require: false

  gem "rspec-rails", "~> 8.1"
  gem "factory_bot_rails", "~> 6.5"
  # Lets the Playwright e2e suite in e2e/ reset the database and call factories (only with E2E=1)
  gem "cypress-on-rails", "~> 1.21"
end

group :development do
  # Use console on exceptions pages [https://github.com/rails/web-console]
  gem "web-console"
end

gem "rails-i18n", "~> 8.1"

gem "tailwindcss-rails", "~> 4.7"
# Pinned exactly: 4.3.3 once shipped a binary that died with "Illegal instruction"
# on older x86_64 CPUs. Check `bin/rails tailwindcss:watch` boots before bumping.
gem "tailwindcss-ruby", "4.3.4"

group :test do
  # Test coverage report in coverage/; configured in .simplecov
  gem "simplecov", require: false
end

# Writes Rails events and errors as JSON lines for Loki (engines/telemetry)
gem "telemetry", path: "engines/telemetry"
