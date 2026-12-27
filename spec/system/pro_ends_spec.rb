# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The alerts of a member whose Pro has ended" do
  include ActiveJob::TestHelper

  let(:member) { create(:user, :pro) }
  let(:apple) { create(:stock, symbol: "AAPL", name: "Apple Inc.", current_price: 100, current_price_date: Date.current) }
  let!(:kept) { create(:price_alert, user: member, created_at: 2.days.ago) }
  let!(:paused) { create(:price_alert, user: member, asset: apple) }

  before do
    driven_by(:rack_test)
    perform_enqueued_jobs { member.update!(plan: :free) }
  end

  def row(alert) = find("#price_alert_#{alert.id}")

  it "lets them choose from the email which one stays on", :aggregate_failures do
    login_as(member, scope: :user)
    link = Nokogiri::HTML(ActionMailer::Base.deliveries.last.html_part.decoded).at_css("a[href*='/indicator_alerts']")
    visit URI(link[:href]).request_uri
    expect(row(paused)).to have_text("The free plan keeps 1 alert on").and have_text("Paused")
    expect(row(kept)).to have_no_text("The free plan")

    within(row(kept)) { click_button "Pause" }
    within(row(paused)) { click_button "Resume" }
    expect(row(paused)).to have_text("Active").and have_no_text("The free plan")
    expect(row(kept)).to have_text("Paused").and have_no_text("The free plan")
  end
end
