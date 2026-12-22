# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Share button", :js do
  it "copies the address of a tested strategy and says so for a moment" do
    accept_cookie_consent
    page.driver.browser.execute_cdp("Browser.grantPermissions", permissions: %w[clipboardReadWrite clipboardSanitizedWrite])
    visit arena_backtest_path(create(:arena_backtest, :succeeded))

    click_button "Share"

    expect(page).to have_button("Copied!")
    copied = page.evaluate_async_script("navigator.clipboard.readText().then(arguments[0])")
    expect(copied).to eq(page.current_url)
    expect(page).to have_button("Share", wait: 5)
  end
end
