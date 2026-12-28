# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena::TestedIdeas" do
  before { create(:arena_backtest, :example, example_key: "golden_cross", example_symbol: "AAPL", sides: { "2025-04-01" => "buy" }) }

  def get_in_frame(path) = get(path, headers: { "Turbo-Frame" => "tested_idea" })
  def text = response.parsed_body.text.tr("\u00a0\u202f", " ").squish

  it "gives the home page's frame the short version, and anyone else the whole test", :aggregate_failures do
    get_in_frame "/alpha-arena/examples/golden-cross/aapl"
    expect(response.parsed_body.css("turbo-frame#tested_idea").size).to eq(1)
    expect(text).to include("Own Apple only while its 50-day average price is above its 200-day average. Yes: it did better than simply holding Apple.",
                            "Golden cross $112,000 worst drop -20%", "Simply holding $105,000 worst drop -30%",
                            "At the close of Apr 30, 2025, this strategy was invested, after buying on Apr 1, 2025.",
                            "Mar 3 to Apr 30, 2025, trading costs included.")
    expect(response.parsed_body.at_css("h1")).to be_nil

    get "/alpha-arena/examples/golden-cross/aapl"
    expect(response.parsed_body.at_css("h1").text).to eq("Golden cross on Apple: the strategy, tested")
  end

  it "sets apart the amount that did better", :aggregate_failures do
    create(:arena_backtest, :example, example_key: "golden_cross", example_symbol: "SPY", total_return_pct: 1, final_value: 101_000)

    { "aapl" => "Golden cross $112,000", "spy" => "Simply holding $105,000" }.each do |asset, better|
      get_in_frame "/alpha-arena/examples/golden-cross/#{asset}"
      expect(response.parsed_body.css(".is-better").map { it.text.squish }).to contain_exactly(start_with(better))
    end
    expect(response.parsed_body.css(".is-asset a").map(&:text)).to eq(["Apple", "S&P 500"])
  end

  it "speaks French on the French address", :aggregate_failures do
    get_in_frame "/fr/alpha-arena/examples/golden-cross/aapl"

    expect(text).to include("Oui : elle a rapporté plus que de simplement conserver Apple.", "Croix dorée 112 000 $ plus forte baisse -20 %")
    expect(response.parsed_body.at_css("a[aria-current]")["href"]).to eq("/fr/alpha-arena/examples/golden-cross/aapl")
  end

  it "has none for a test that hasn't run, doesn't exist or isn't on the home page", :aggregate_failures do
    create(:arena_backtest, :example, example_key: "golden_cross", example_symbol: "MSFT")
    create(:arena_backtest, :example, example_key: "breakout", example_symbol: "AAPL")

    %w[golden-cross/nvda no-such-idea/aapl golden-cross/msft breakout/aapl].each do |test|
      get_in_frame "/alpha-arena/examples/#{test}"

      expect(response).to have_http_status(:not_found), test
    end
  end
end
