# frozen_string_literal: true

require "capybara/rspec"
require "selenium/webdriver"

# Configure Capybara to use Selenium with headless Chrome for JavaScript tests
Capybara.register_driver :selenium_chrome_headless do |app|
  options = Selenium::WebDriver::Chrome::Options.new
  options.add_argument("--headless")
  options.add_argument("--disable-gpu")
  options.add_argument("--no-sandbox")
  options.add_argument("--disable-dev-shm-usage")
  options.add_argument("--window-size=1400,900")
  options.add_argument("--lang=en")
  options.add_preference("intl.accept_languages", "en-US,en")

  Capybara::Selenium::Driver.new(app, browser: :chrome, options: options)
end

# Use headless Chrome for JavaScript tests
Capybara.javascript_driver = :selenium_chrome_headless

# Give async (JS-driven) assertions enough time to settle without per-call
# `wait:` overrides scattered through the specs. Chart panes render after a
# round-trip + Chartkick draw, so 5s is the suite-wide ceiling.
Capybara.default_max_wait_time = 5

# Default to rack_test for non-JS tests
Capybara.default_driver = :rack_test

# Set server host and port. Offset by TEST_ENV_NUMBER so parallel_tests workers
# (each booting their own headless Chrome) don't collide on the same port.
Capybara.server_host = "localhost"
Capybara.server_port = 3001 + ENV.fetch("TEST_ENV_NUMBER", "0").to_i

RSpec.configure do |config|
  config.before(:suite) do
    Rails.application.routes.finalize!
    Warden.test_mode!
  end

  config.after(:each, type: :system) do
    Capybara.reset_sessions!
  end

  config.before(:each, type: :feature) do |example|
    Capybara.current_driver = if example.metadata[:js]
                                Capybara.javascript_driver
                              else
                                Capybara.default_driver
                              end
  end

  config.before(:each, type: :feature, js: true) do
    visit "/"
    page.execute_script("localStorage.setItem('cookie_consent', 'accepted')")
  end

  # The browser log buffer is shared by every example using the same session and
  # only drains when read, so an example asserting on console output would
  # otherwise inherit the errors logged by whichever example ran before it.
  config.before(:each, type: :feature, js: true) do
    page.driver.browser.logs.get(:browser)
  end

  config.after(:each, type: :feature) do
    Capybara.reset_sessions!
    Capybara.use_default_driver
  end
end
