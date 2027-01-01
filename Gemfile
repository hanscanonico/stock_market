# frozen_string_literal: true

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

gem "pg"

gem "csv"

# Pagination [https://github.com/ddnexus/pagy]
gem "pagy", "~> 43.8"

# Share pictures through the image's libvips, required where drawn: a missing library never stops a boot
gem "ruby-vips", require: false

# Authentication
gem "devise"

# Authorization
gem "cancancan"

# Use Active Model has_secure_password [https://guides.rubyonrails.org/active_model_basics.html#securepassword]
# gem "bcrypt", "~> 3.1.7"

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem "tzinfo-data", platforms: %i[windows jruby]

# Use the database-backed adapters for Rails.cache, Active Job, and Action Cable
gem "solid_cable"
gem "solid_cache"
gem "solid_queue"

# Reduces boot times through caching; required in config/boot.rb
gem "bootsnap", require: false

# Add HTTP asset caching/compression and X-Sendfile acceleration to Puma [https://github.com/basecamp/thruster/]
gem "thruster", require: false

group :development, :test do
  # See https://guides.rubyonrails.org/debugging_rails_applications.html#debugging-with-the-debug-gem
  gem "debug", platforms: %i[mri windows], require: "debug/prelude"

  # Enhanced debugging with Pry
  gem "pry-byebug"
  gem "pry-rails"

  # Static analysis for security vulnerabilities [https://brakemanscanner.org/]
  gem "brakeman", require: false

  gem "rubocop", require: false
  gem "rubocop-capybara", require: false
  gem "rubocop-factory_bot", require: false
  gem "rubocop-performance", require: false
  gem "rubocop-rails", require: false
  gem "rubocop-rspec", require: false
  gem "rubocop-rspec_rails", require: false

  # Lint ERB templates (runs RuboCop on Ruby inside <% %>) [https://github.com/Shopify/erb_lint]
  gem "erb_lint", require: false

  gem "database_consistency", require: false
  gem "i18n-tasks", require: false

  # RSpec for testing
  gem "factory_bot_rails"
  gem "faker"
  gem "rails-controller-testing"
  gem "rspec-rails"
  gem "shoulda-matchers"
  gem "simplecov", require: false

  # Run the test suite across multiple processes [https://github.com/grosser/parallel_tests]
  gem "parallel_tests"
end

group :development do
  # Use console on exceptions pages [https://github.com/rails/web-console]
  gem "web-console"

  # Language server: diagnostics, go-to-definition, etc. [https://github.com/Shopify/ruby-lsp]
  gem "ruby-lsp", require: false

  # Preview emails in browser instead of sending
  gem "letter_opener"
end

group :test do
  # Use system testing [https://guides.rubyonrails.org/testing.html#system-testing]
  gem "capybara"
  gem "selenium-webdriver"
end

gem "dockerfile-rails", ">= 1.7", group: :development

gem "rack-attack"
gem "resend", "~> 1.25"
gem "stripe"

gem "sentry-rails"
gem "sentry-ruby"

gem "anthropic", require: false

# The Model Context Protocol server that AI assistants connect to, at /mcp (ADR 0035)
gem "mcp", "~> 1.15"

# The sign-in of AI assistants: the OAuth server that /mcp trusts (ADR 0035)
gem "doorkeeper", "~> 6.0"

# Chrome-impersonating libcurl for Yahoo's chart endpoint; loaded only when a fetch runs (ADR 0010)
gem "ethon-impersonate", require: false

# Feature flags, stored in Postgres and set from /admin/flipper (ADR 0011)
gem "flipper", "~> 1.5"
gem "flipper-active_record", "~> 1.5"
gem "flipper-ui", "~> 1.5"

# Notifications on phones and computers, through the push service of each browser (ADR 0033)
gem "web-push", "~> 3.1"

# Google sign-in through Devise omniauthable; the csrf gem makes the POST request phase check the Rails token
gem "omniauth-google-oauth2"
gem "omniauth-rails_csrf_protection"
