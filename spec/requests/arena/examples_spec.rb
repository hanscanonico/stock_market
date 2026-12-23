# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena::Examples" do
  before do
    create(:arena_backtest, :example, example_key: "golden_cross")
    create(:arena_backtest, :example, example_key: "golden_cross", example_symbol: "BTC-USD")
  end

  it "is open to search engines, with one address per language", :aggregate_failures do
    english = %w[/alpha-arena/examples/golden-cross /alpha-arena/examples/golden-cross/btc-usd]
    [*english, *english.map { |path| "/fr#{path}" }].each do |path|
      get path

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.at_css("link[rel=canonical]")["href"]).to end_with(path)
      expect(response.body).not_to include('content="noindex')
      expect(response.parsed_body.at_css("title").text).to include("2025-2025")
    end
  end

  it "opens its description with the result, and says where the page sits", :aggregate_failures do
    get "/fr/alpha-arena/examples/golden-cross/btc-usd"

    expect(response.parsed_body.at_css("meta[name=description]")["content"])
      .to start_with("100\u202F000\u00A0$ sont devenus 112\u202F000\u00A0$ du 3 mars 2025 au 30 avril 2025.")
    schemas = response.parsed_body.css("script[type='application/ld+json']").map { |script| JSON.parse(script.text) }
    crumbs = schemas.find { |schema| schema["@type"] == "BreadcrumbList" }.fetch("itemListElement")
    expect(crumbs.map { |crumb| crumb.values_at("position", "name", "item") })
      .to eq([[1, "Alpha Arena", "http://www.example.com/fr/alpha-arena"],
              [2, I18n.t("arena.examples.headline", locale: :fr), "http://www.example.com/fr/alpha-arena/examples"],
              [3, "Croix dorée sur le Bitcoin", nil]])
  end

  it "adds to its description how often the strategy won, once it has sold enough", :aggregate_failures do
    create(:arena_backtest, :example, :often_right, example_key: "breakout", example_symbol: "SPY")
    create(:arena_backtest, :example, :often_right, example_key: "breakout", days_invested_pct: nil)
    create(:arena_backtest, :example, :often_right, example_key: "rsi_30_70", closed_trades_count: 4, winning_trades_count: 4)
    ends = { "breakout/spy" => "Holding SPY gave $105,000. The strategy won 90% of its 10 closed trades and was invested 20% of the time.",
             "breakout" => "Holding SPY gave $105,000. The strategy won 90% of its 10 closed trades.",
             "rsi-30-70" => Arena::RuleTemplate.find("rsi_30_70").pitch }

    ends.each do |path, ending|
      get "/alpha-arena/examples/#{path}"
      expect(response.parsed_body.at_css("meta[name=description]")["content"]).to end_with(ending)
    end
  end

  it "leaves out what holding gave while the tests cover different days" do
    create(:arena_backtest, :example, example_key: "golden_cross", example_symbol: "SPY")
    create(:arena_backtest, :example, example_key: "breakout", example_symbol: "SPY", benchmark_return_pct: -12)
    get "/alpha-arena/examples"

    expect(response.parsed_body.css(".arena-singles tbody td:nth-child(2)").map(&:text)).to eq(["—", "$105,000"])
  end

  it "reads the asset from the address only" do
    get "/alpha-arena/examples/golden-cross?asset=btc-usd"

    expect(response.parsed_body.at_css("h1").text).to eq("Golden cross: the strategy, tested")
  end

  it "answers 404 for an unknown strategy and for one without a result", :aggregate_failures do
    %w[moon-shot breakout golden_cross golden-cross/spy golden-cross/BTC-USD golden-cross/ko].each do |path|
      get "/alpha-arena/examples/#{path}"

      expect(response).to have_http_status(:not_found)
    end
  end

  it "is in the sitemap with the last day of its prices, unlike a strategy without a result", :aggregate_failures do
    get "/sitemap.xml"

    entries = Nokogiri::XML(response.body).remove_namespaces!.xpath("//url").select do |url|
      url.at("loc").text.end_with?("/alpha-arena/examples/golden-cross", "/alpha-arena/examples/golden-cross/btc-usd")
    end
    expect(entries.map { |entry| entry.at("lastmod").text }.tally).to eq("2025-04-30" => 4)
    expect(response.body).not_to include("/alpha-arena/examples/breakout")
  end
end
