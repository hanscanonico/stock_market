# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin asset list", :js do
  before do
    login_as(create(:user, role: "admin"), scope: :user)
    accept_cookie_consent
  end

  it "announces a sync that starts while the page is open" do
    visit admin_instruments_path
    expect(page).to have_css("turbo-cable-stream-source[connected]", visible: :all)

    DailyAssetUpdateJob.perform_now(category: "stock", only_synced: true)
    expect(page).to have_css("#toast_container", text: "Queued 0 Stocks asset updates.")
  end
end
