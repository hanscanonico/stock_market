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

  it "says how trades are made, as the form and the result of a member's own test do", :aggregate_failures do
    own = create(:arena_backtest, :succeeded, user: create(:user))

    [arena_example_path(slug: "golden-cross"), new_arena_backtest_path, arena_backtest_path(token: own.token)].each do |path|
      get path

      expect(main_text).to include("Past performance does not predict future returns. Each trade the strategy asks for is made at the close that gives its signal")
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
              [3, "Croix dorée sur le bitcoin", nil]])
  end

  it "says what the strategy does, what it made, then where it stands, before any detail", :aggregate_failures do
    create(:arena_backtest, :example, :often_right, example_symbol: "SPY", sides: { "2025-04-01" => "buy" })
    get "/alpha-arena/examples/golden-cross/spy"

    expect(response.parsed_body.at_css(".page-lead").text)
      .to eq("Own the S&P 500 (SPY) only while the 50-day average price is above the 200-day average. " \
             "The money waits in cash the rest of the time.")
    outline = response.parsed_body.css("main h1, main h2, main canvas, main .arena-stats, main p:contains('no real trades')")
    expect(outline.map { it.text.squish.presence || it.name }.first(7))
      .to match(["Golden cross on the S&P 500 (SPY): the strategy, tested",
                 "$100,000 became $112,000: $7,000 more than holding the S&P 500 (SPY), which became $105,000.",
                 "canvas", a_string_starting_with("Hypothetical backtest"), "Where it stands now",
                 a_string_including("Worst drop"), a_string_including("Winning trades")])
    expect(response.parsed_body.text.scan("Hypothetical backtest: no real trades.").size).to eq(1)
    expect(response.parsed_body.at_css("h2:contains('Where it stands now') + p").text)
      .to eq("At the close of Apr 30, 2025, this strategy was invested, after buying on Apr 1, 2025.")
  end

  it "says beside a single asset's result what the same rules did on the stocks of the weekly study", :aggregate_failures do
    def outcome = response.parsed_body.at_css("#outcome").text.squish

    create(:arena_backtest, :example, example_symbol: "SPY")
    get "/alpha-arena/examples/golden-cross/spy"
    expect(outcome).not_to include("one at a time")

    store_screen_studies("golden_cross" => 1)
    get "/alpha-arena/examples/golden-cross/spy"
    expect(outcome).to end_with("Tested on 4 US stocks one at a time, it made more than simply holding on 25% of them.")

    get "/alpha-arena/examples/golden-cross"
    expect(outcome).not_to include("one at a time")
  end

  it "adds to its description how often the strategy won, once it has sold enough", :aggregate_failures do
    create(:arena_backtest, :example, :often_right, example_key: "breakout", example_symbol: "SPY")
    create(:arena_backtest, :example, :often_right, example_key: "breakout", days_invested_pct: nil)
    create(:arena_backtest, :example, :often_right, example_key: "rsi_30_70", closed_trades_count: 4, winning_trades_count: 4)
    ends = { "breakout/spy" => "Holding the S&P 500 (SPY) gave $105,000. The strategy won 90% of its 10 closed trades and was invested 20% of the time.",
             "breakout" => "Holding the S&P 500 (SPY) gave $105,000. The strategy won 90% of its 10 closed trades.",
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

  describe "the same trades on random dates" do
    def section(path = "", **result)
      create(:arena_backtest, :example, :often_right, example_key: "breakout", example_symbol: "SPY", **result)
      get "#{path}/alpha-arena/examples/breakout/spy"
      response.parsed_body.css("#luck p").map { |paragraph| paragraph.text.squish.gsub(/[[:space:]]/, " ") }
    end

    let(:random) { { random_beaten_pct: 62.7, random_low_value: 81_234, random_median_value: 105_678, random_high_value: 140_000 } }

    it "says how many did worse, rounded down, and what they ended with", :aggregate_failures do
      line, range = section(**random)

      expect(line).to end_with("The strategy's own dates did better in 62% of cases. That isn't enough to rule out chance: " \
                               "the test doesn't show that the rules pick good days.")
      expect(range).to eq("The middle random result was $105,678, and nine in ten fell between $81,234 and $140,000.")
    end

    it "never rounds up to every case" do
      expect(section(**random, random_beaten_pct: 99.9).first)
        .to end_with("in 99% of cases. Chance rarely does that well. But when many strategies are tested, a few get there by luck alone.")
    end

    it "speaks French", :aggregate_failures do
      line, range = section("/fr", **random, random_beaten_pct: 3)

      expect(line).to start_with("Nous avons rejoué ces achats et ces ventes 1 000 fois")
        .and end_with("ici, les règles ont choisi de mauvais jours.")
      expect(range).to start_with("Le résultat du milieu parmi ces tirages est de 105 678 $")
    end

    it "is left out without a comparison" do
      expect(section).to be_empty
    end
  end

  describe "the page of them all" do
    def lead(path = nil)
      get "#{path}/alpha-arena/examples"
      response.parsed_body.at_css(".page-lead").text.tr("\u00a0\u202f", " ")
    end

    it "answers its question with the tests on all the stocks, in both languages", :aggregate_failures do
      templates = %w[dip_in_uptrend golden_cross].map { |key| Arena::RuleTemplate.find(key) }
      allow(Arena::RuleTemplate).to receive(:all).and_return(templates)
      allow(Arena::StockResult).to receive(:stocks).and_return(Asset.where(id: create(:stock)))
      templates.zip([250_000, 150_000]) { |template, made| create(:arena_stock_result, example_key: template.key, final_value: made) }

      expect(lead).to eq("Often. On 1 US stocks over ten years, 2 well-known strategies made more than simply holding in 50% of the 2 tests.")
      expect(lead("/fr")).to start_with("Elles font souvent mieux. Sur 1 actions américaines")
    end

    it "says how its tests are made until those have run" do
      expect(lead("/fr")).to start_with("Chaque stratégie est partie de 100 000 $")
    end

    it "shows a visitor what is free, and a member the tests they have run", :aggregate_failures do
      visitor, member = [nil, create(:user)].map do |user|
        sign_in user if user
        get "/alpha-arena/examples"
        main_text
      end

      expect([visitor, member]).to all(include("Write your own rules"))
      expect([visitor, member].map { |text| [text.include?("Free: 10 tests a day"), text.include?("My tests")] })
        .to eq([[true, false], [false, true]])
    end

    it "says why strategies with a whole list to choose from do better than on one stock" do
      Arena::Backtest.examples.first.update!(even_split: [["2025-03-03", 100_000.0], ["2025-04-30", 108_000.0]])
      get "/alpha-arena/examples"

      expect(main_text).to include("an equal split over the whole list beat the S&P 500 too")
    end

    it "gives what the mix of its benchmark and cash that fell as much became, beside a list whose page says it", :aggregate_failures do
      example = Arena::Backtest.examples.first
      example.update!(build(:arena_backtest, :calmer).slice(*%w[starts_on ends_on benchmark_symbol benchmark equity final_value
                                                                total_return_pct benchmark_return_pct max_drawdown_pct
                                                                benchmark_max_drawdown_pct same_fall_share_pct same_fall_value]))
      get "/alpha-arena/examples"
      table = response.parsed_body.at_css("table")
      expect(table.css("thead th").map { |cell| cell.text.squish }).to include("Same fall, with cash")
      expect(table.css("tbody td").map { |cell| cell.text.squish }).to include("$108,400")

      example.update!(final_value: 130_000, total_return_pct: 30)
      get "/alpha-arena/examples"
      expect(response.parsed_body.css("table tbody td").map { |cell| cell.text.squish }).not_to include("$108,400")
    end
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
