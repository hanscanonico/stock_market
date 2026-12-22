# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Saved screens and alerts on a phone", :js do
  let(:user) { create(:user, :pro) }
  let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }

  before do
    create(:saved_screener, :notifying, user: user, name: "Oversold watch")
    create(:indicator_alert, user: user, asset: stock, last_triggered_at: 2.days.ago)
    login_as(user, scope: :user)
    accept_cookie_consent
  end

  # Selenium reuses one browser across examples, so the viewport must not leak.
  after { clear_emulated_width }

  def buttons_past_the_edge
    page.evaluate_script(<<~JS)
      [...document.querySelectorAll(".alert-row-right > *")]
        .filter((el) => el.getBoundingClientRect().right > document.documentElement.clientWidth)
        .map((el) => el.textContent.trim())
    JS
  end

  [390, 360].product(%w[/saved_screeners /indicator_alerts]).each do |width, path|
    it "keeps every button of #{path} on a #{width} px screen", :aggregate_failures do
      emulate_width(width)
      visit path

      expect(page).to have_css(".alert-row-right .btn-danger")
      expect(buttons_past_the_edge).to be_empty
    end
  end
end
