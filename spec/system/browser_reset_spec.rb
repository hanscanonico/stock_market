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
end
