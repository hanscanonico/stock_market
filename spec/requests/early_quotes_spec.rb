# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Prices asked for as a page opens" do
  include ActiveJob::TestHelper

  include_context "with live quotes"

  let(:opening) { { "Sec-Fetch-Dest" => "document" } }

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

  {
    "/instruments/AAPL" => [["RefreshLiveQuotesJob", %w[AAPL], true]],
    "/" => [["RefreshLiveQuotesJob", %w[AAPL MSFT ^GSPC], false]],
    "/instruments?category=stock" => [["RefreshLiveQuotesJob", %w[AAPL MSFT], false]],
    "/compare/aapl-vs-msft" => [["RefreshLiveQuotesJob", %w[AAPL MSFT], false]],
    "/markets-today" => [["RefreshLiveQuotesJob", %w[^GSPC], false]],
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

  it "asks for those of a watchlist" do
    user = create(:user)
    create(:watchlist_item, user: user, asset: Asset.find_by!(symbol: "MSFT"))
    login_as(user, scope: :user)
    get "/watchlist", headers: opening

    expect(asked).to eq([["RefreshLiveQuotesJob", %w[MSFT], false]])
  end

  it "asks for the main markets even if the home page's list doesn't show them" do
    stub_const("LiveQuotes::PriceList::MOST", 1)
    get "/", headers: opening

    expect(asked).to eq([["RefreshLiveQuotesJob", %w[AAPL ^GSPC], false]])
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
