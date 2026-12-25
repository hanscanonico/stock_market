# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Names for screen readers" do
  it "makes the cookie banner a named region, in each language", :aggregate_failures do
    { "/about" => "Cookie settings", "/fr" => "Gérer les cookies" }.each do |path, name|
      get path

      expect(response.parsed_body.at("[role=region][data-cookie-consent-target=banner]")["aria-label"]).to eq(name)
    end
  end

  it "leaves no column of the instruments table without a header" do
    create(:stock, symbol: "AAPL")
    login_as(create(:user), scope: :user)

    get "/instruments"

    names = response.parsed_body.css(".assets-table th").map { |header| header["aria-label"] || header.text.strip }
    expect(names).to all(be_present).and include("Watchlist")
  end
end
