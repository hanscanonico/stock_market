# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Language bar", :js do
  before do
    driven_by(:selenium_chrome_headless)
    accept_cookie_consent
    emulate_width(320)
  end

  after { clear_emulated_width }

  it "leads an English reader out of a French page, and is gone there", :aggregate_failures do
    visit "/fr/pricing"
    expect(page.evaluate_script("document.documentElement.scrollWidth")).to eq(320)
    click_link "Read this page in English"

    expect(page).to have_current_path("/pricing").and have_css("h1", text: "Free to use")
    expect(page).to have_no_css(".language-bar")
  end
end
