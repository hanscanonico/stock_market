# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A member whose Pro has ended" do
  include ActiveJob::TestHelper

  let(:member) { create(:user, :pro) }
  let(:apple) { create(:stock, symbol: "AAPL", name: "Apple Inc.", current_price: 100, current_price_date: Date.current) }
  let!(:kept) { create(:price_alert, user: member, created_at: 2.days.ago) }
  let!(:paused) { create(:price_alert, user: member, asset: apple) }

  before do
    create(:arena_agent, :private_agent, user: member, name: "Dip Buyer", created_at: 2.days.ago)
    create(:arena_agent, :private_agent, user: member, name: "Nova")
    driven_by(:rack_test)
    perform_enqueued_jobs { member.update!(plan: :free) }
    login_as(member, scope: :user)
  end

  def row(alert) = find("#price_alert_#{alert.id}")

  it "chooses from the email which alert stays on", :aggregate_failures do
    visit_link_of_last_email(to: "/indicator_alerts")
    expect(row(paused)).to have_text("The free plan keeps 1 alert on").and have_text("Paused")
    expect(row(kept)).to have_no_text("The free plan")

    within(row(kept)) { click_button "Pause" }
    within(row(paused)) { click_button "Resume" }
    expect(row(paused)).to have_button("Pause").and have_no_text("The free plan")
    expect(row(kept)).to have_text("Paused").and have_no_text("The free plan")
  end

  it "chooses from the email which Arena agent trades", :aggregate_failures do
    visit_link_of_last_email(to: "/alpha-arena/agents")
    expect(page).to have_css("tr", text: "Nova").and have_text("Live agents: 1 of 1")
    within("tr", text: "Nova") { click_button "Run this one instead" }

    expect(page).to have_text("Nova trades again from the next daily turn")
    expect(find("tr", text: "Dip Buyer")).to have_text("Paused").and have_button("Run this one instead")
    expect(find("tr", text: "Nova")).to have_no_text("Paused")
  end
end
