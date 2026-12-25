# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Asset picker library" do
  let(:library) { ActionController::Base.helpers.asset_path("tom-select.js") }

  def preloaded = response.parsed_body.css("link[rel=modulepreload]").pluck("href")

  it "is not downloaded ahead on a page without a picker, nor is the report of errors", :aggregate_failures do
    get about_path

    expect(preloaded).to be_present
    expect(preloaded).not_to include(library)
    expect(preloaded.grep(/sentry/)).to be_empty
  end

  it "is downloaded ahead on each page with one", :aggregate_failures do
    create(:stock_value, asset: create(:stock, symbol: "AAPL"), date: Date.yesterday)
    sign_in create(:user, :pro)

    [comparisons_path, investment_simulations_path, instrument_path("AAPL"), new_indicator_alert_path,
     new_arena_agent_path].each do |path|
      get path

      expect(response.parsed_body.css("[data-controller~=tom-select]")).to be_present, path
      expect(preloaded).to include(library), path
    end
  end
end
