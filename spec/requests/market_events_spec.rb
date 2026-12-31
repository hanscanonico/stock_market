# frozen_string_literal: true

require "rails_helper"

RSpec.describe "What happened next" do
  include ActiveSupport::Testing::TimeHelpers

  let(:stock) { create(:stock, symbol: "NVDA", name: "NVIDIA Corporation") }

  def seed(asset, size = 300)
    sessions = (Date.new(2020, 1, 1)..).lazy.select(&:on_weekday?).first(size)
    seed_asset_values(asset, sessions) { |_date, i| { close: 100 + (i % 7), open: 100 } }
  end

  def robots = response.parsed_body.at_css("meta[name=robots]")&.[]("content")
  def canonical = response.parsed_body.at_css("link[rel=canonical]")["href"]

  describe "the question in the address" do
    before { seed(stock) }

    it "lets search engines index a chosen question", :aggregate_failures do
      get "/what-happened-next/NVDA/falls-10-percent-in-a-week"

      expect(response).to have_http_status(:ok)
      expect(robots).to be_nil
      expect(canonical).to eq("https://vantage-ledger.com/what-happened-next/NVDA/falls-10-percent-in-a-week")
    end

    it "keeps every other question out of their index", :aggregate_failures do
      get "/what-happened-next/NVDA/rises-3-percent-in-a-day"

      expect(response).to have_http_status(:ok)
      expect(robots).to eq("noindex")
    end

    it "moves a symbol written in lower case to its own address" do
      get "/what-happened-next/nvda/death-cross"

      expect(response).to redirect_to("/what-happened-next/NVDA/death-cross")
    end

    it "answers in French" do
      get "/fr/what-happened-next/NVDA/death-cross"

      expect(response.body).to include("Quand Nvidia a fait un death cross, que s’est-il passé ensuite").or include("Quand Nvidia a fait un death cross, que s&#39;est-il passé ensuite")
    end

    it "shows any day beside fewer than 20 cases, without a share or a test of chance for the cases", :aggregate_failures do
      get "/what-happened-next/NVDA/falls-3-percent-in-a-day"
      body = response.parsed_body
      rows = body.css("#market_event_summary tbody tr").map { |row| row.css("td").map { it.text.squish } }

      expect(body.css("#market_event_cases tbody tr").size).to be_between(1, 19)
      expect(rows.size).to eq(4)
      expect(rows.map(&:first)).to all(eq("— too few"))
      expect(rows.map(&:last)).to all(match(/\A[+\-−]?\d+\.\d%\s+\d+%\z/))
      expect(body.css("#market_event_summary thead th").map(&:text)).to eq(["Later", "After the cases", "Any day"])
      expect(body.at_css("#market_event_chance")).to be_nil
    end

    it "says where an asset stands today, and speaks of alerts, unless its prices have ended", :aggregate_failures do
      travel_to Time.utc(2021, 2, 24, 23)
      gone = create(:stock, symbol: "GONE")
      allow(AssetTakeover).to receive(:closed).and_call_original
      allow(AssetTakeover).to receive(:closed).with("GONE", on: Date.current).and_return(instance_double(AssetTakeover))
      late = create(:stock, symbol: "LATE")
      [[stock, 300], [gone, 300], [late, 270]].each do |asset, size|
        seed(asset, size)
        asset.refresh_price_cache!
      end

      shown = [stock, gone, late].map do |asset|
        get "/what-happened-next/#{asset.symbol}/falls-3-percent-in-a-day"
        expect(response.parsed_body.at_css("#market_event_cases")).to be_present
        text = response.parsed_body.at_css("main").text
        [text.include?("Where it stands today"), text.match?(/alert|Email me/i)]
      end
      expect(shown).to eq([[true, true], [false, false], [false, false]])
    end

    it "says that the move never happened, without a list", :aggregate_failures do
      get "/what-happened-next/NVDA/rises-20-percent-in-a-week"

      expect(response.parsed_body.at_css("#market_event_answer").text).to eq("Nvidia never rose 20% or more in a week in the closes we hold, since 2020.")
      expect(response.parsed_body.at_css("#market_event_cases")).to be_nil
    end

    it "ignores parameters nobody asked for" do
      get "/what-happened-next/NVDA/death-cross", params: { page: { x: 1 }, all: %w[a b] }

      expect(response).to have_http_status(:ok)
    end
  end

  describe "a question that has no answer" do
    it "is not found for an unknown asset or move, or an interest rate", :aggregate_failures do
      seed(stock)
      create(:interest_rate, symbol: "^TNX")

      %w[/what-happened-next/NOPE/death-cross /what-happened-next/NVDA/falls-11-percent-in-a-week
         /what-happened-next/%5ETNX/death-cross /what-happened-next/NVDA/DEATH-CROSS].each do |address|
        get address
        expect(response).to have_http_status(:not_found), address
      end
    end

    it "says so for an asset without enough closes, out of search engines", :aggregate_failures do
      seed(stock, 50)
      get "/what-happened-next/NVDA/golden-cross"

      expect(response.body).to include("We don’t hold enough closes").or include("We don&#39;t hold enough closes")
      expect(robots).to eq("noindex")
    end
  end

  describe "the questions people ask" do
    def rows
      get "/what-happened-next"
      response.parsed_body.css("#market_event_questions tbody tr").map { |row| row.css("th, td").map { it.text.squish } }
    end

    before do
      allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
      stock.update!(last_synced_at: Time.current)
      create(:index, symbol: "^GSPC", name: "S&P 500")
    end

    it "sets each share against any day's, or a small number of cases alone, the S&P 500 first" do
      cells = { "falls-10-percent-in-a-week" => [1_234, 61.4, 58.6], "rsi-under-30" => [7, nil, nil], "death-cross" => [0, nil, nil] }
              .transform_values { |count, share, any| MarketEvents::MonthLaterService::Cell.new(count: count, share: share, any: any) }
      allow(MarketEvents::MonthLaterService).to receive(:kept) { |asset:| cells if asset == stock }

      expect(rows).to eq(
        [["S&P 500", "The S&P 500 falls 10% or more in a week: See", "The S&P 500 has its RSI go under 30: See", "The S&P 500 makes a death cross: See"],
         [stock.processed_name, "Nvidia falls 10% or more in a week: 61% of 1,234 vs 59% after any day", "Nvidia has its RSI go under 30: 7 cases", "Nvidia makes a death cross: never"]]
      )
    end

    it "works out nothing for the visitor", :aggregate_failures do
      allow(MarketEvents::AnswerService).to receive(:call).and_call_original

      expect(rows.size).to eq(2)
      expect(MarketEvents::AnswerService).not_to have_received(:call)
    end

    it "links the questions asked of one asset alone too" do
      get "/what-happened-next"

      expect(response.parsed_body.css(".instrument-link-list a").to_h { [it.text, it["href"]] })
        .to eq("The S&P 500 falls 3% or more in a day" => "/what-happened-next/%5EGSPC/falls-3-percent-in-a-day",
               "The S&P 500 closes lower 5 sessions in a row" => "/what-happened-next/%5EGSPC/5-lower-closes-in-a-row")
    end
  end

  describe "the form" do
    before { stock }

    it "sends a question to its own address" do
      get "/what-happened-next", params: { symbol: "NVDA", event: "rsi-under-30" }

      expect(response).to redirect_to("/what-happened-next/NVDA/rsi-under-30")
    end

    it "sends a symbol written in lower case to its own address" do
      get "/what-happened-next", params: { symbol: "nvda", event: "death-cross" }

      expect(response).to redirect_to("/what-happened-next/NVDA/death-cross")
    end

    it "stays on the form for an incomplete or tampered question", :aggregate_failures do
      [{ symbol: "NVDA" }, { symbol: "NVDA", event: "nope" }, { symbol: ["NVDA"], event: { a: 1 } }, { symbol: "^TNX", event: "death-cross" }].each do |params|
        get "/what-happened-next", params: params
        expect(response).to have_http_status(:ok), params.inspect
      end
    end
  end
end
