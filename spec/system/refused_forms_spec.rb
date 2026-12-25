# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A refused form", :js do
  let(:user) { create(:user) }

  before do
    login_as(user, scope: :user)
    accept_cookie_consent
    emulate_width(320)
  end

  after { clear_emulated_width }

  def place_of(selector) = page.evaluate_script("document.querySelector('#{selector}').getBoundingClientRect().toJSON()")
  def window_height = page.evaluate_script("innerHeight")

  it "takes the reader to the field to correct, far down the page", :aggregate_failures do
    visit edit_user_registration_path
    expect(page).to have_css("#user_email:focus")
    fill_in "Current password", with: "wrong"
    click_button "Save changes"

    expect(page).to have_css("#user_current_password[aria-invalid=true]:focus").and have_css(".password-field + .form-error", text: "This isn't your current password")
    expect(place_of("#user_current_password")["top"]).to be > place_of(".navbar")["bottom"]
    expect(place_of("#user_current_password_error")["bottom"]).to be < window_height
  end

  it "shows its top if the reason is there", :aggregate_failures do
    create(:price_alert, user: user)
    apple = create(:stock, symbol: "AAPL", current_price: 340, current_price_date: Date.current)
    visit new_price_alert_path(asset_id: apple.id)
    fill_in "Price to reach", with: "350"
    click_button "Save alert"

    expect(page).to have_css("[role=alert]", text: "The free plan has one active alert")
    expect(page.evaluate_script("scrollY")).to eq(0)
  end
end
