# frozen_string_literal: true

require "capybara/rspec"
require "selenium/webdriver"
require "capybara/selenium/driver"

# Chrome 158 rejects the "*" origin Capybara 3.40 sends to Storage.clearDataForOrigin on reset.
module ChromeResetWithoutWildcardOrigin
  def execute_cdp(cmd, **params)
    return super unless cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"

    super("Storage.clearCookies")
    super(cmd, **params, origin: "http://#{Capybara.server_host}:#{Capybara.server_port}")
  end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeResetWithoutWildcardOrigin)

Capybara.register_driver :selenium_chrome_headless do |app|
  options = Selenium::WebDriver::Chrome::Options.new
  options.add_argument("--headless")
  options.add_argument("--disable-gpu")
  options.add_argument("--no-sandbox")
  options.add_argument("--disable-dev-shm-usage")
  options.add_argument("--window-size=1400,900")
  options.add_argument("--lang=en")
  # html has scroll-behavior: smooth, which slows these specs down and can move a button from under a click.
  options.add_argument("--disable-smooth-scrolling")
  options.add_preference("intl.accept_languages", "en-US,en")
  # After a form sign-in, Chrome's save and leak prompts swallow later input, even the next example's first click.
  options.add_preference("credentials_enable_service", false)
  options.add_preference("profile.password_manager_enabled", false)
  options.add_preference("profile.password_manager_leak_detection", false)

  Capybara::Selenium::Driver.new(app, browser: :chrome, options: options)
end

Capybara.javascript_driver = :selenium_chrome_headless

# Capybara 3.40 resets sessions by clearing storage for origin "*", which Chrome 158 rejects as
# an invalid URL; the app under test only ever runs on Capybara's own server origin.
module ChromeStorageResetOrigin
  def execute_cdp(cmd, **args)
    args = args.merge(origin: "http://#{Capybara.server_host}:#{Capybara.server_port}") if args[:origin] == "*"
    super
  end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeStorageResetOrigin)

# Chart panes render after a round-trip plus a Chartkick draw; 5s avoids per-call `wait:` overrides.
Capybara.default_max_wait_time = 5

Capybara.default_driver = :rack_test

# Offset by TEST_ENV_NUMBER so parallel_tests workers don't collide on one port.
Capybara.server_host = "localhost"
Capybara.server_port = 3001 + ENV.fetch("TEST_ENV_NUMBER", "0").to_i

module CookieConsentHelpers
  def accept_cookie_consent
    visit "/up"
    page.execute_script("localStorage.setItem('cookie_consent', 'accepted')")
  end
end

RSpec.configure do |config|
  config.include CookieConsentHelpers, type: :system
  config.include CookieConsentHelpers, type: :feature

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

  config.before(:each, :js, type: :feature) do
    accept_cookie_consent
  end

  # The browser log buffer is per session and only drains when read; drain it so examples
  # never inherit the previous example's console errors.
  config.before(:each, :js, type: :feature) do
    page.driver.browser.logs.get(:browser)
  end

  config.after(:each, type: :feature) do
    Capybara.reset_sessions!
    Capybara.use_default_driver
  end
end
