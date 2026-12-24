# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The site on a home screen", :js do
  before { create(:index, symbol: "^GSPC", current_price: 7_300, daily_change_percent: 0.4, current_price_date: 1.day.ago.to_date) }

  after { touch_screen(false) }

  def touch_screen(enabled) = page.driver.browser.execute_cdp("Emulation.setTouchEmulationEnabled", enabled: enabled)

  { "/markets-today" => "Add this site to your home screen", "/fr/markets-today" => "ajoutez ce site à votre écran d'accueil" }.each do |path, hint|
    it "is suggested to a phone, and not to a computer, at #{path}", :aggregate_failures do
      visit path
      expect(page).to have_css("h1").and have_no_text(hint)

      touch_screen(true)
      expect(page).to have_text(hint)
    end
  end

  it "passes the browser's own check of a site to install" do
    visit "/markets-today"
    errors = page.driver.browser.execute_cdp("Page.getInstallabilityErrors").fetch("installabilityErrors")

    expect(errors.pluck("errorId")).to be_empty
  end
end
