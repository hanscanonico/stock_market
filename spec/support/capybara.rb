# frozen_string_literal: true

require "capybara/rspec"
require "selenium/webdriver"
require "capybara/selenium/driver"

Capybara.register_driver :selenium_chrome_headless do |app|
  options = Selenium::WebDriver::Chrome::Options.new
  options.add_argument("--headless")
  options.add_argument("--disable-gpu")
  options.add_argument("--no-sandbox")
  options.add_argument("--disable-dev-shm-usage")
  options.add_argument("--window-size=1400,900")
  options.add_argument("--lang=en")
  # A click would miss its target on a page that still slides (spec/support/motion.rb).
  options.add_argument("--force-prefers-reduced-motion")
  options.add_preference("intl.accept_languages", "en-US,en")
  # After a form sign-in, Chrome's save and leak prompts swallow later input, even the next example's first click.
  options.add_preference("credentials_enable_service", false)
  options.add_preference("profile.password_manager_enabled", false)
  options.add_preference("profile.password_manager_leak_detection", false)

  Capybara::Selenium::Driver.new(app, browser: :chrome, options: options)
end

Capybara.javascript_driver = :selenium_chrome_headless

# Capybara 3.40 resets a session by clearing the storage of the origin "*", which Chrome 158 refuses. It also keeps
# service workers, whose update check, a second or more after a page, reaches the server during the next examples.
module ChromeStorageReset
  def execute_cdp(cmd, **args)
    return super unless args[:origin] == "*"

    # Also ends the pages kept alive for Back. Must come first: a late answer to them would bring the cookies back.
    super("Network.clearBrowserCache")
    super(cmd, **args, origin: "http://#{Capybara.server_host}:#{Capybara.server_port}",
                       storageTypes: "#{args[:storageTypes]},service_workers")
  end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeStorageReset)

# Chrome 159 can answer so for an element whose page has just been replaced. As a stale element, Capybara finds it again.
module ReplacedPageAsStaleElement
  REPLACED = "does not belong to the document"

  def execute(...)
    super
  rescue Selenium::WebDriver::Error::UnknownError => e
    raise unless e.message.include?(REPLACED)

    raise Selenium::WebDriver::Error::StaleElementReferenceError, e.message
  end
end
Selenium::WebDriver::Remote::Bridge.prepend(ReplacedPageAsStaleElement)

# A page is served before its scripts run: until then, a button that they drive does nothing.
module VisitUntilControllersConnect
  CONNECTED = <<~JS
    !document.querySelector("script[type=importmap]") || [...document.querySelectorAll("[data-controller]")].every((element) =>
      element.dataset.controller.trim().split(/\\s+/).every((name) =>
        window.Stimulus?.getControllerForElementAndIdentifier(element, name)))
  JS

  # Gives up in silence, for the pages whose scripts an example holds back.
  def visit(path)
    super
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + Capybara.default_max_wait_time
    sleep 0.01 until evaluate_script(CONNECTED) || Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline
  end
end
Capybara::Selenium::Driver.prepend(VisitUntilControllersConnect)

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
    # Chrome asks for it a while after the page and without cookies: it would use up the next login_as or logout.
    Warden.asset_paths.push(%r{/manifest\.webmanifest\z})
  end

  # In a browser, so would the prices that an open page asks for by itself. A request spec signs in to ask for them.
  live_requests = %r{/live(-|\z)}
  config.before(:each, :js) { Warden.asset_paths.push(live_requests) }
  config.after(:each, :js) { Warden.asset_paths.delete(live_requests) }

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
