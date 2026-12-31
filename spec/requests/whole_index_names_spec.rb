# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The names of indexes in headings" do
  let(:held) { '<span class="nowrap">S&amp;P 500</span>' }

  before do
    index = create(:index, symbol: "^GSPC", name: "S&P 500")
    seed_asset_values(index, (Date.current.prev_year(2)..Date.current).to_a) { |_date, i| { close: 100 + i } }
  end

  it "are held together in a page, its part below the main one and a frame", :aggregate_failures do
    get "/instruments/%5EGSPC"
    expect(response.parsed_body.at_css("h1 .nowrap").text).to eq("S&P 500")
    expect(response.parsed_body.at_css("#price-alert-title .nowrap").text).to eq("S&P 500")

    get "/investment_simulations", params: { asset_symbol: "^GSPC" }, headers: { "Turbo-Frame" => "simulation_results" }
    expect(response.body).to match(%r{<h2 class="simulation-outcome">.*#{held}.*</h2>}m)
  end

  it "leave files and data as they are", :aggregate_failures do
    get "/robots.txt"
    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include("nowrap")
  end
end
