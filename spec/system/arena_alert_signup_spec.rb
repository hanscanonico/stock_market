# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A stranger setting an alert from a tested strategy" do
  include ActiveJob::TestHelper

  let(:email) { "stranger@example.com" }
  let(:password) { "password123" }
  let(:condition) { "Price (close) crosses above SMA (200)" }

  before { driven_by(:rack_test) }

  def fill_in_credentials
    fill_in "user_email", with: email
    fill_in "user_password", with: password
  end

  it "finds it filled in after confirming the account", :aggregate_failures do
    example = create(:arena_backtest, :example, example_key: "200_day_average", example_symbol: "SPY")
    visit arena_example_path(**example.example.path_params)
    expect(find_link(condition)["data-turbo-prefetch"]).to eq("false")
    click_link condition

    expect(page).to have_text("It will be waiting for you.")
    fill_in_credentials
    fill_in "user_password_confirmation", with: password
    perform_enqueued_jobs { click_button I18n.t("devise.registrations.new.sign_up_button") }

    link = Capybara.string(ActionMailer::Base.deliveries.last.body.decoded).find("a[href*='confirmation_token']")[:href]
    visit URI(link).request_uri
    fill_in_credentials
    click_button I18n.t("devise.sessions.new.sign_in_button")

    expect(page).to have_text("Filled in for you: #{condition}.")
    expect(page).to have_css("turbo-frame[src*='selected=#{Asset.find_by(symbol: 'SPY').id}']")
  end
end
