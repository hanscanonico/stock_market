# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::ShowPage do
  let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let!(:value1) { create(:stock_value, asset: stock, date: 3.days.ago, close: 150.0) }
  let!(:value2) { create(:stock_value, asset: stock, date: 2.days.ago, close: 151.0) }
  let!(:value3) { create(:stock_value, asset: stock, date: 1.day.ago,  close: 152.0) }

  def build(**params)
    window_params = ActionController::Parameters.new({ symbol: stock.symbol }.merge(params)).permit!
    described_class.build(window: Assets::ChartWindow.resolve(params: window_params))
  end

  describe "presenter attributes" do
    it "returns an Assets::ShowPage instance" do
      expect(build).to be_a(described_class)
    end

    it "exposes asset" do
      expect(build.asset).to eq(stock)
    end

    it "exposes asset_values" do
      expect(build.asset_values).to contain_exactly(value1, value2, value3)
    end

    it "exposes data_points_count" do
      expect(build.data_points_count).to eq(3)
    end

    it "exposes data_points_count without issuing a count query" do
      presenter = build
      counts = []
      subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") do |*, payload|
        counts << payload[:sql] if payload[:sql].include?('SELECT COUNT(*) FROM "asset_values"')
      end
      begin
        presenter.data_points_count
      ensure
        ActiveSupport::Notifications.unsubscribe(subscriber)
      end
      expect(counts).to be_empty
    end

    it "offers no comparison choices without an active comparison" do
      create(:stock, symbol: "MSFT")

      expect(build.comparison_choices).to be_empty
    end

    it "offers only the active comparison as a choice" do
      other = create(:stock, symbol: "MSFT")

      expect(build(compare_with: other.symbol).comparison_choices).to eq([other])
    end

    context "with multiple values" do
      it "exposes price_stats" do
        presenter = build
        expect(presenter.price_stats).to be_present
        expect(presenter.price_stats[:first_price]).to eq(150.0)
        expect(presenter.price_stats[:last_price]).to eq(152.0)
      end
    end

    context "with only one value" do
      it "exposes nil price_stats" do
        single = create(:stock)
        create(:stock_value, asset: single, date: Date.current, close: 99.0)
        window = Assets::ChartWindow.resolve(params: ActionController::Parameters.new(symbol: single.symbol).permit!)
        presenter = described_class.build(window: window)
        expect(presenter.price_stats).to be_nil
      end
    end

    context "with a currency to convert to" do
      def priced(from, to, asset = create(:stock, currency: "USD"))
        [[8.days.ago, from], [1.day.ago, to]].each do |date, price|
          create(:stock_value, asset: asset, date: date, base_price: price, low: price, high: price)
        end
        asset.symbol
      end

      let(:symbol) { priced(100.0, 120.0) }

      before { priced(1.0, 1.25, create(:foreign_exchange, base_currency: "EUR", quote_currency: "USD")) }

      it "converts the returns", :aggregate_failures do
        week = ->(**params) { build(symbol: symbol, **params).returns_strip.find { |cell| cell[:label] == "1W" }[:value] }

        expect(week.call).to be_within(0.001).of(20)
        expect(week.call(display_currency: "EUR")).to be_within(0.001).of(-4)
      end

      it "converts both sides of a comparison" do
        page = build(symbol: symbol, compare_with: priced(100.0, 110.0), display_currency: "EUR", comparison_mode: "1")

        expect(page.comparison_stats).to include(main: be_within(0.001).of(-4), comparison: be_within(0.001).of(-12))
      end
    end

    it "exposes chart_data with one dataset" do
      expect(build.chart_data[:datasets].length).to eq(1)
    end

    it "exposes chart_options with the stock title" do
      title = build.chart_options[:plugins][:title][:text]
      expect(title).to eq("AAPL Price Chart")
    end
  end

  describe "the figures of the chart" do
    def written_as(asset, *closes, **)
      seed_asset_values(asset, closes.each_index.map { |day| Date.new(2026, 1, 5) + day }) { |_, day| { close: closes[day] } }
      page = described_class.build(window: Assets::ChartWindow.resolve(params: { symbol: asset.symbol, ** }))
      page.chart_options[:scales][:y].then { |scale| [scale[:title][:text], scale[:ticks][:format]] }
    end

    def money(currency, least = 2, most = least)
      { style: "currency", currency: currency, minimumFractionDigits: least, maximumFractionDigits: most }
    end

    it "are prices in the currency of the asset", :aggregate_failures do
      expect(written_as(create(:stock, symbol: "MC.PA", currency: "EUR"), 338.14, 340.0)).to eq(["Price (€)", money("EUR")])
      expect(written_as(create(:stock, symbol: "AAPL2", currency: "USD"), 0.12, 338.14)).to eq(["Price ($)", money("USD")])
    end

    it "have up to four decimals under one unit" do
      expect(written_as(create(:crypto, symbol: "DOGE-USD", currency: "USD"), 1.2, 0.0967)).to eq(["Price ($)", money("USD", 2, 4)])
    end

    it "follow the currency the prices are converted into", :aggregate_failures do
      seed_asset_values(create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD"), [Date.new(2026, 1, 5)]) { { close: 1.25 } }

      expect(written_as(create(:stock, symbol: "NEAR", currency: "USD"), 1.2, display_currency: "EUR")).to eq(["Price (€)", money("EUR", 2, 4)])
      expect(written_as(create(:index, symbol: "^NDX", currency: "USD"), 100.0, display_currency: "EUR")).to eq(["Price (€)", money("EUR")])
    end

    it "are ready for an asset without a price yet" do
      expect(written_as(create(:stock, symbol: "NEW", currency: "USD"))).to eq(["Price ($)", money("USD")])
    end

    it "keep the decimals a currency pair is quoted with", :aggregate_failures do
      expect(written_as(create(:foreign_exchange, symbol: "EURUSD=X", currency: "USD"), 1.0707))
        .to eq(["Price ($)", money("USD", 4)])
      expect(written_as(create(:foreign_exchange, symbol: "USDJPY=X", currency: "JPY"), 161.69))
        .to eq(["Price (¥)", money("JPY", 2)])
    end

    it "keep the decimals of the currency a pair is converted into" do
      seed_asset_values(create(:foreign_exchange, symbol: "USDJPY=X", base_currency: "USD", quote_currency: "JPY"), [Date.new(2026, 1, 5)]) { { close: 160.0 } }

      expect(written_as(create(:foreign_exchange, symbol: "EURUSD=X", currency: "USD"), 1.0707, display_currency: "JPY"))
        .to eq(["Price (¥)", money("JPY", 2)])
    end

    it "stay points for an index whose compared asset has no price" do
      create(:stock, symbol: "MSFT")

      expect(written_as(create(:index, symbol: "^GSPC", currency: "USD"), 7318.07, compare_with: "MSFT")).to eq(["Points", {}])
    end

    it "are points for an index and percentages for a rate", :aggregate_failures do
      expect(written_as(create(:index, symbol: "^GSPC", currency: "USD"), 7318.07)).to eq(["Points", {}])
      expect(written_as(create(:interest_rate, symbol: "^TNX", currency: "USD"), 5.01)).to eq(["Rate (%)", Charts::NumberFormat::PERCENT])
    end

    it "are changes in percent beside another asset, and prices where that one has none", :aggregate_failures do
      other = create(:stock, symbol: "MSFT")
      create(:stock_value, asset: other, date: Date.new(2026, 1, 5), close: 300.0)
      asset = create(:stock, symbol: "NEW", currency: "USD")

      expect(written_as(asset, 100.0, 104.0, compare_with: "MSFT")).to eq(["Performance (%)", Charts::NumberFormat::PERCENT])
      other.asset_values.delete_all
      expect(described_class.build(window: Assets::ChartWindow.resolve(params: { symbol: "NEW", compare_with: "MSFT" })).chart_options)
        .to include(plugins: hash_including(title: hash_including(text: "NEW Price Chart")),
                    scales: hash_including(y: hash_including(title: hash_including(text: "Price ($)"), ticks: { format: money("USD") })))
    end
  end

  describe "volume" do
    let(:index) { create(:index, symbol: "^IBEX") }
    let(:sessions) { (0...100).map { |n| Date.new(2026, 1, 1) + n } }

    def volume_on_first(count) = seed_asset_values(index, sessions) { |_, i| { volume: i < count ? 900 : 0 } }

    it "is there for an asset that trades" do
      expect(build.volume?).to be(true)
    end

    it "is missing for an asset without any" do
      volume_on_first(0)
      expect(build(symbol: "^IBEX").volume?).to be(false)
    end

    it "is missing with a few stray days" do
      volume_on_first(2)
      expect(build(symbol: "^IBEX").volume?).to be(false)
    end

    it "is there for the years before a source stopped sending it, and missing after", :aggregate_failures do
      volume_on_first(3)
      expect(build(symbol: "^IBEX").volume?).to be(true)
      expect(build(symbol: "^IBEX", start_date: "2026-01-04").volume?).to be(false)
    end

    it "is missing for a period without prices" do
      expect(build(end_date: "1950-01-01").volume?).to be(false)
    end
  end

  describe "date filtering" do
    it "filters asset_values by start_date and end_date" do
      presenter = build(start_date: 2.days.ago.to_date.to_s, end_date: Date.current.to_s)
      expect(presenter.asset_values).to contain_exactly(value2, value3)
    end

    it "exposes start_date and end_date" do
      presenter = build(start_date: "2025-01-01", end_date: "2025-12-31")
      expect(presenter.start_date).to eq(Date.parse("2025-01-01"))
      expect(presenter.end_date).to eq(Date.parse("2025-12-31"))
    end

    it "ignores invalid date strings" do
      presenter = build(start_date: "not-a-date")
      expect(presenter.start_date).to be_nil
    end
  end

  describe "history" do
    it "keeps an early start_date" do
      expect(build(start_date: 5.years.ago.to_date.to_s).start_date).to eq(5.years.ago.to_date)
    end
  end

  describe "comparison" do
    let(:other) { create(:stock, symbol: "MSFT") }

    before do
      create(:stock_value, asset: other, date: 2.days.ago, close: 300.0)
      create(:stock_value, asset: other, date: 1.day.ago,  close: 301.0)
    end

    it "loads the comparison asset" do
      expect(build(compare_with: other.symbol).comparison_asset).to eq(other)
    end

    it "loads comparison_asset_values" do
      expect(build(compare_with: other.symbol).comparison_asset_values.count).to eq(2)
    end

    it "includes comparison symbol in chart title" do
      title = build(compare_with: other.symbol).chart_options[:plugins][:title][:text]
      expect(title).to eq("AAPL Price Chart vs MSFT")
    end

    context "with an unknown compare_with symbol" do
      it "returns nil comparison_asset" do
        expect(build(compare_with: "UNKNOWN").comparison_asset).to be_nil
      end
    end
  end

  describe "display currency" do
    let(:fx_pair) do
      create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD")
    end

    before do
      (1..3).each do |i|
        create(:stock_value, asset: fx_pair, date: i.days.ago.to_date,
                             close: 1.1, open: 1.09, high: 1.11, low: 1.08)
      end
    end

    it "uses the requested display_currency" do
      expect(build(display_currency: "EUR").display_currency).to eq("EUR")
    end

    it "populates available_currencies" do
      expect(build.available_currencies).to include("USD", "EUR")
    end
  end

  describe "AI description" do
    context "without a description" do
      it "has no about text" do
        expect(build.about_text).to be_nil
        expect(build.about_paragraphs).to be_empty
      end

      it "falls back to the generic SEO description" do
        expect(build.seo_description)
          .to eq(I18n.t("seo.asset.description", name: "Apple Inc.", symbol: "AAPL"))
      end
    end

    context "with descriptions in several locales" do
      let(:english_body) { "#{'Apple designs consumer electronics and software. ' * 5}\n\nIts price follows demand." }

      before do
        create(:asset_description, asset: stock, locale: "en", body: english_body)
        create(:asset_description, asset: stock, locale: "fr", body: "Apple conçoit des appareils.")
      end

      it "exposes the description of the current locale" do
        expect(build.about_text).to eq(english_body)
        I18n.with_locale(:fr) { expect(build.about_text).to eq("Apple conçoit des appareils.") }
      end

      it "splits it into paragraphs on blank lines" do
        expect(build.about_paragraphs).to eq([english_body.split("\n\n").first.strip, "Its price follows demand."])
      end

      it "uses a word-boundary excerpt of it as the SEO description" do
        seo = build.seo_description

        expect(seo.length).to be <= described_class::SEO_DESCRIPTION_LENGTH
        expect(seo).to start_with("Apple designs consumer electronics")
        expect(seo).to end_with("...")
        expect(seo).not_to include("\n")
        expect(english_body.squish).to include(seo.delete_suffix("..."))
      end
    end
  end
end
