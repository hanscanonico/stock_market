# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Prices asked for as a page opens" do
  include ActiveJob::TestHelper

  include_context "with live quotes"

  let(:opening) { { "Sec-Fetch-Dest" => "document" } }
  let(:live_addresses) { %w[/instruments/AAPL/live-quote?period=week /live-prices?symbols=AAPL /live-movers /live-arena] }

  before do
    %w[AAPL MSFT].each { |symbol| seed_closes(create(:stock, symbol: symbol), from: 3.weeks.ago.to_date, to: 3.days.ago.to_date) }
    create(:index, symbol: "^GSPC", current_price: 6000, current_price_date: 3.days.ago.to_date)
    round = create(:arena_round, agent: create(:arena_agent, horizon: "week", slug: "rider"))
    create(:arena_position, round: round, asset: Asset.find_by!(symbol: "AAPL"))
    value_round(round)
  end

  # [job, symbols asked for, whether the chart of the day is needed too]
  def asked
    enqueued_jobs.map do |job|
      symbols, options = job["arguments"]
      [job["job_class"], Array(symbols).sort, options&.fetch("day", nil)]
    end
  end

  it "asks for the rate of the euro too for a price in dollars on a French page alone", :aggregate_failures do
    create(:foreign_exchange, symbol: "EURUSD=X", currency: "USD", current_price: 1.07, current_price_date: 1.day.ago.to_date)
    Asset.where(symbol: %w[AAPL MSFT]).find_each { |asset| asset.update!(currency: "USD") }
    get "/instruments/MSFT", headers: opening
    expect(asked).to eq([["RefreshLiveQuotesJob", %w[MSFT], true]])

    clear_enqueued_jobs
    get "/fr/instruments/AAPL", headers: opening
    expect(asked).to eq([["RefreshLiveQuotesJob", %w[AAPL], true], ["RefreshLiveQuotesJob", %w[EURUSD=X], false]])

    publish(live_quote("AAPL", points: [[1.minute.ago, 110.0]]))
    get "/fr/instruments/AAPL/live-quote"
    expect(response.headers["X-Next-Update"]).to eq("1")

    get "/instruments/AAPL/live-quote"
    expect(response.headers["X-Next-Update"]).to eq("15")

    publish(live_quote("EURUSD=X", price: 1.08))
    get "/fr/instruments/AAPL/live-quote"
    expect(response.headers["X-Next-Update"]).to eq("15")
  end

  it "asks for the rate of the euro too for a price in euros on an English page alone", :aggregate_failures do
    create(:foreign_exchange, symbol: "EURUSD=X", currency: "USD", current_price: 1.07, current_price_date: 1.day.ago.to_date)
    create(:stock, symbol: "MC.PA", currency: "EUR", current_price: 370, current_price_date: 1.day.ago.to_date)
    get "/fr/instruments/MC.PA", headers: opening
    expect(asked).to eq([["RefreshLiveQuotesJob", %w[MC.PA], true]])

    clear_enqueued_jobs
    get "/instruments/MC.PA", headers: opening
    expect(asked).to eq([["RefreshLiveQuotesJob", %w[EURUSD=X], false]])
  end

  it "asks for the rate of the pound for a fund in pounds" do
    create(:foreign_exchange, symbol: "GBPUSD=X", base_currency: "GBP", currency: "USD", current_price: 1.28, current_price_date: 1.day.ago.to_date)
    create(:etf, symbol: "EQQQ.L", currency: "GBP", current_price: 530, current_price_date: 1.day.ago.to_date)
    get "/instruments/EQQQ.L", headers: opening

    expect(asked).to eq([["RefreshLiveQuotesJob", %w[EQQQ.L], true], ["RefreshLiveQuotesJob", %w[GBPUSD=X], false]])
  end

  it "asks for the rate of the currency its reader chose, and does without if it isn't one", :aggregate_failures do
    create(:foreign_exchange, symbol: "GBPUSD=X", base_currency: "GBP", currency: "USD", current_price: 1.28, current_price_date: 1.day.ago.to_date)
    Asset.find_by!(symbol: "AAPL").update!(currency: "USD")
    publish(live_quote("AAPL", points: [[1.minute.ago, 110.0]]))
    get "/instruments/AAPL/live-quote?currency=GBP"
    expect(asked).to eq([["RefreshLiveQuotesJob", %w[GBPUSD=X], false]])
    expect(response.body).to include("(£1 = $1.2800)")

    %w[currency=USD currency= currency=XXX currency[]=GBP].each do |query|
      clear_enqueued_jobs
      get "/instruments/AAPL/live-quote?#{query}"
      expect(response).to have_http_status(:ok), query
      expect(asked).to be_empty, query
      expect(response.body).not_to include("asset-price-local"), query
    end

    create(:foreign_exchange, symbol: "EURUSD=X", currency: "USD", current_price: 1.1, current_price_date: 1.day.ago.to_date)
    get "/fr/instruments/AAPL/live-quote?currency=XXX"
    expect(response.body).to include("soit 100,00\u00a0€")
  end

  it "asks for the rate of the euro once a minute, and doesn't wait for one that the source leaves out", :aggregate_failures do
    create(:foreign_exchange, symbol: "EURUSD=X", currency: "USD", current_price: 1.07, current_price_date: 1.day.ago.to_date)
    Asset.find_by!(symbol: "AAPL").update!(currency: "USD")
    { 50.seconds => [], 70.seconds => [["RefreshLiveQuotesJob", %w[EURUSD=X], false]] }.each do |age, jobs|
      clear_enqueued_jobs
      publish(live_quote("AAPL", points: [[1.minute.ago, 110.0]]), live_quote("EURUSD=X", price: 1.08, fetched_at: age.ago))
      get "/fr/instruments/AAPL/live-quote"
      expect(asked).to eq(jobs), age.inspect
    end

    Rails.cache.clear
    publish(live_quote("AAPL", points: [[1.minute.ago, 110.0]]), asked: %w[AAPL EURUSD=X])
    get "/fr/instruments/AAPL/live-quote"
    expect(response.headers["X-Next-Update"]).to eq("15")
  end

  {
    "/instruments/AAPL" => [["RefreshLiveQuotesJob", %w[AAPL], true]],
    "/" => [["RefreshLiveQuotesJob", %w[AAPL MSFT ^GSPC], true]],
    "/instruments?category=stock" => [["RefreshLiveQuotesJob", %w[AAPL MSFT], false]],
    "/compare/aapl-vs-msft" => [["RefreshLiveQuotesJob", %w[AAPL MSFT], true]],
    "/markets-today" => [["RefreshLiveQuotesJob", %w[^GSPC], true]],
    "/movers" => [["RefreshMarketMoversJob", [], nil]],
    "/alpha-arena" => [["RefreshLiveQuotesJob", %w[AAPL], false]],
    "/alpha-arena/rider" => [["RefreshLiveQuotesJob", %w[AAPL], false]]
  }.each do |path, jobs|
    it "asks for those of #{path} if a browser opens it, and only then", :aggregate_failures do
      get path
      get path, headers: { "Sec-Fetch-Dest" => "empty" }
      get path, headers: opening.merge("Sec-Purpose" => "prefetch;prerender")
      expect(asked).to be_empty

      get path, headers: opening
      expect(response).to have_http_status(:ok)
      expect(asked).to eq(jobs)
    end

    it "shows #{path} even if the queue is down", :aggregate_failures do
      failure = SolidQueue::Job::EnqueueError.new("the queue is down")
      [RefreshLiveQuotesJob, RefreshMarketMoversJob].each { |job| allow(job).to receive(:perform_later).and_raise(failure) }
      allow(Sentry).to receive(:capture_exception)
      get path, headers: opening

      expect(response).to have_http_status(:ok)
      expect(Sentry).to have_received(:capture_exception).with(failure)
    end
  end

  {
    "PerplexityBot" => "Mozilla/5.0 AppleWebKit/537.36 (KHTML, like Gecko; compatible; PerplexityBot/1.0; +https://perplexity.ai/perplexitybot)",
    "Baidu" => "Mozilla/5.0 (compatible; Baiduspider-render/2.0; +http://www.baidu.com/search/spider.html)",
    "GoogleOther" => "Mozilla/5.0 (Linux; Android 6.0.1; Nexus 5X Build/MMB29P) AppleWebKit/537.36 (KHTML, like Gecko) " \
                     "Chrome/150.0.0.0 Mobile Safari/537.36 (compatible; GoogleOther)",
    "a link's preview on Facebook" => "facebookexternalhit/1.1 (+http://www.facebook.com/externalhit_uatext.php)",
    "a link's preview in Teams" => "Mozilla/5.0 (Windows NT 6.1; WOW64) AppleWebKit/537.36 (KHTML, like Gecko) " \
                                   "Chrome/46.0.2486.0 Safari/537.36 SkypeUriPreview Preview/0.5"
  }.each do |name, user_agent|
    it "asks for none for #{name}, even with a browser's headers or its scripts", :aggregate_failures do
      get "/instruments/AAPL", headers: opening.merge("User-Agent" => user_agent)
      expect(response).to have_http_status(:ok)

      live_addresses.each do |path|
        get path, headers: { "User-Agent" => user_agent }
        expect(response).to have_http_status(:no_content)
        expect(response.headers).not_to include("X-Next-Update")
      end
      expect(asked).to be_empty
    end
  end

  it "asks for those of a page opened on a phone whose brand ends like a crawler's name" do
    cubot = "Mozilla/5.0 (Linux; Android 11; CUBOT X50) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/150.0.0.0 Mobile Safari/537.36"
    get "/instruments/AAPL", headers: opening.merge("User-Agent" => cubot)

    expect(asked).to eq([["RefreshLiveQuotesJob", %w[AAPL], true]])
  end

  it "asks for those of a watchlist" do
    user = create(:user)
    create(:watchlist_item, user: user, asset: Asset.find_by!(symbol: "MSFT"))
    login_as(user, scope: :user)
    get "/watchlist", headers: opening

    expect(asked).to eq([["RefreshLiveQuotesJob", %w[MSFT], true]])
  end

  it "asks for the main markets even if the home page's list doesn't show them" do
    stub_const("LiveQuotes::PriceList::MOST", 1)
    get "/", headers: opening

    expect(asked).to eq([["RefreshLiveQuotesJob", %w[AAPL ^GSPC], true]])
  end

  it "asks once, for the page's own request as well" do
    get "/instruments/AAPL", headers: opening
    get "/instruments/AAPL/live-quote"

    expect(enqueued_jobs.size).to eq(1)
  end

  it "asks for nothing that is fresh, ranked by its last close or switched off", :aggregate_failures do
    publish(live_quote("AAPL"), live_quote("MSFT"))
    get "/instruments/AAPL", headers: opening
    get "/compare/aapl-vs-msft", headers: opening
    get "/instruments?sort=rises", headers: opening
    Flipper.disable(:live_quotes)
    get "/", headers: opening
    get "/movers", headers: opening

    expect(asked).to be_empty
  end
end
