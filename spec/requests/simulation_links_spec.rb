# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The links that lead to a simulation" do
  let(:links) { response.parsed_body.css('a[href*="investment_simulations?"]') }

  before { seed_asset_values(create(:stock, symbol: "VOO"), [3.months.ago.to_date, 1.day.ago.to_date]) { { close: 100 } } }

  it "are not loaded on hover from a page of results, which would use up another one of a guest's day", :aggregate_failures do
    get investment_simulations_path(asset_symbol: "VOO", amount: 100, start_date: 3.months.ago.to_date)

    expect(JSON.parse(cookies[:investment_simulation_count])["simulations"].size).to eq(1)
    expect(links.pluck("href")).to contain_exactly(start_with("/fr/investment_simulations?"))
    expect(links.pluck("data-turbo-prefetch")).to all(eq("false"))
  end

  it "are not loaded on hover from a guide", :aggregate_failures do
    seed_asset_values(create(:index, symbol: "^SP500TR"), Array.new(48) { |i| Date.new(2021, 1, 1) >> i }) { { close: 100 } }
    get article_path(slug: Article.find("dollar-cost-averaging").slug)

    expect(links).not_to be_empty
    expect(links.pluck("data-turbo-prefetch")).to all(eq("false"))
  end
end
