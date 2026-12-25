# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The browser's reset between two examples", :js do
  def service_workers
    page.evaluate_async_script("navigator.serviceWorker.getRegistrations().then((all) => arguments[0](all.length))")
  end

  it "removes the service worker, whose late update check would take the next example's sign-in", :aggregate_failures do
    visit "/up"
    page.evaluate_async_script("navigator.serviceWorker.register('/service-worker.js').then(() => arguments[0]())")
    expect(service_workers).to eq(1)

    Capybara.reset_sessions!
    visit "/up"
    expect(service_workers).to eq(0)
  end

  it "ends the pages kept for Back before it clears the cookies, which their requests would bring back", :aggregate_failures do
    visit "/up"
    page.execute_script("window.alive = true")
    browser = page.driver.browser
    allow(browser).to receive(:execute_cdp).and_call_original

    Capybara.reset_sessions!
    expect(browser).to have_received(:execute_cdp).with("Network.clearBrowserCache").ordered
    expect(browser).to have_received(:execute_cdp).with("Storage.clearDataForOrigin", any_args).ordered

    page.go_back
    expect(page).to have_current_path("/up")
    expect(page.evaluate_script("window.alive")).to be_nil
  end
end
