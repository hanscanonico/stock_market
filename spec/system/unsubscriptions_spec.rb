# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The link that stops an email" do
  let(:user) { create(:user) }
  let(:alert) { create(:indicator_alert, :gone_off, user: user, asset: create(:stock, symbol: "AAPL")) }

  before { driven_by(:rack_test) }

  it "works without signing in, and leads back to the alerts", :aggregate_failures do
    email = IndicatorAlertMailer.triggered(user, [alert])
    link = Nokogiri::HTML(email.html_part.decoded).css("a").find { |a| a.text == "Stop these emails" }
    visit URI(link["href"]).path
    click_button "Stop these emails"

    expect(page).to have_text("Done. You won't get these emails anymore.")
    expect(alert.reload).not_to be_active
    expect(page).to have_link("Back to your alerts", href: "/indicator_alerts")
  end
end
