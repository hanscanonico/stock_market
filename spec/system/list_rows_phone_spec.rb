# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Saved searches and alerts on a phone", :js do
  before { accept_cookie_consent }

  # Selenium reuses one browser across examples, so the viewport must not leak.
  after { clear_emulated_width }

  def past_the_edge
    page.evaluate_script(<<~JS)
      [...document.querySelectorAll(".alert-row *")]
        .filter((el) => el.getBoundingClientRect().right > document.documentElement.clientWidth)
        .map((el) => el.textContent.trim())
    JS
  end

  def sign_in_with_rows(user)
    create(:saved_screener, user: user, name: "x" * 60, notify: user.pro?)
    apple = create(:stock, name: "Apple Inc.")
    seed_asset_values(apple, Array.new(40) { |i| i.days.ago.to_date }) { |_, i| { close: 1000 + i } }
    create(:indicator_alert, user: user, asset: apple, last_triggered_at: 2.days.ago)
    login_as(user, scope: :user)
  end

  %i[free pro].product(%i[en fr]).each do |plan, locale|
    it "keeps every row of a #{plan} user on a 360 px screen in #{locale}", :aggregate_failures do
      sign_in_with_rows(create(:user, plan: plan, locale: locale))
      emulate_width(360)

      [saved_screeners_path, indicator_alerts_path].each do |path|
        visit path

        expect(page).to have_css("html[lang=#{locale}] .alert-row button", text: I18n.t("alerts.actions.delete", locale: locale))
        expect(past_the_edge).to be_empty
        expect(page).to have_css(".alert-sketch", visible: :visible) if path == indicator_alerts_path
      end
    end
  end
end
