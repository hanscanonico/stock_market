# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The largest moves of a stock at its current price" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:tesla) { Asset.find_by!(symbol: "TSLA") }
  let(:last) { tesla.current_price.to_f }

  # Ten rises and ten falls of 5% late in 2025, a fall of 20% in March, then calm.
  before do
    travel_to(Time.utc(2026, 12, 23, 17))
    changes = ([5, -5] * 10) + Array.new(280, 0)
    days = 0.step.lazy.map { |back| Date.new(2026, 12, 22) - back }.select(&:on_weekday?).first(changes.size).reverse
    changes[days.index(Date.new(2026, 3, 10))] = -20
    { "TSLA" => :stock, "^GSPC" => :index, "BTC-USD" => :crypto }.each do |symbol, type|
      close = 100.0
      closes = changes.map { |change| close *= 1 + (change / 100.0) }
      asset = create(type, symbol: symbol, currency: "USD")
      seed_asset_values(asset, days) { |_date, i| { open: closes[i], close: closes[i] } }
      asset.refresh_price_cache!
    end
  end

  def move(percent, symbol: "TSLA", **) = publish(live_quote(symbol, price: last * (1 + (percent / 100.0)), previous_close: last, **))

  def now(path = "/live-record-days/TSLA")
    get path, headers: { "Accept" => "text/vnd.turbo-stream.html" }
    response.parsed_body.css("turbo-stream[target^=study_now_] template").sole.text.squish
  end

  it "follows the stock alone, from its last close on", :aggregate_failures do
    get "/best-and-worst-days/TSLA", headers: { "Sec-Fetch-Dest" => "document" }

    page = response.parsed_body
    expect(page.at_css("[id^=index_now_]").text.squish).to include("$#{format('%.2f', last)} Close Dec 22")
    expect(page.at_css("[id^=study_now_]").text).to be_blank
    expect(page.at_css("#live_indexes")["data-live-quotes-url-value"]).to eq("/live-record-days/TSLA")
    expect(enqueued_jobs.sole["arguments"].first).to eq(["TSLA"])
  end

  it "says where the day would stand among the worst or the best", :aggregate_failures do
    move(-12)
    expect(now).to end_with("This change would rank number 2 among its 10 worst days since 2025.")
    expect(response.body).to include(ERB::Util.h("$#{format('%.2f', last * 0.88)}"))
    expect(response.headers["X-Next-Update"]).to eq("30")

    travel 1.second
    move(6)
    expect(now).to end_with("This change would rank number 1 among its 10 best days since 2025.")
  end

  it "says it of the session that is over, until the tables have it", :aggregate_failures do
    move(-12, opens_at: Time.utc(2026, 12, 23, 14, 30), closes_at: Time.utc(2026, 12, 23, 16))
    expect(now).to end_with("This change ranks number 2 among its 10 worst days since 2025. " \
                            "The tables below will include it once the close is in, overnight.")

    seed_asset_values(tesla, [Date.new(2026, 12, 23)]) { { close: last * 0.88 } }
    tesla.refresh_price_cache!
    expect(now).to eq("Its largest one-day fall since Mar 10, 2026 (−20.00%).")
  end

  it "ranks the day of a coin too" do
    move(-12, symbol: "BTC-USD", zone: "UTC")

    expect(now("/live-record-days/BTC-USD")).to end_with("This change would rank number 2 among its 10 worst days since 2025.")
  end

  it "says nothing on a calmer day" do
    move(-3)

    expect(now).not_to include("rank")
  end

  it "speaks French as the page opens" do
    move(-12)
    get "/fr/best-and-worst-days/TSLA"

    expect(response.parsed_body.at_css("[id^=study_now_]").text.squish)
      .to match(/Cette variation se classerait n°\s2 parmi ses 10 plus fortes baisses en un jour depuis 2025\.\z/)
  end

  it "knows no other stock" do
    get "/live-record-days/IBM"

    expect(response).to have_http_status(:not_found)
  end

  it "is reached from the page of the stock, and not from another's", :aggregate_failures do
    create(:stock, symbol: "IBM", currency: "USD", current_price: 200, current_price_date: Date.new(2026, 12, 22))
    get "/instruments/TSLA"
    link = response.parsed_body.at_css("a[href='/best-and-worst-days/TSLA']")
    expect(link.text).to eq("Tesla stock: its biggest one-day drops and gains")
    expect(link.parent.text).to include("what the S&P 500 did each time")

    get "/instruments/IBM"
    expect(response.parsed_body.css("a[href*='best-and-worst-days/']")).to be_empty
  end

  it "is reached from the page of a stock that no guide mentions" do
    create(:stock, symbol: "HOOD", currency: "USD", current_price: 200, current_price_date: Date.new(2026, 12, 22))
    get "/instruments/HOOD"

    expect(response.parsed_body.css(".article-related-link").pluck("href")).to eq(["/best-and-worst-days/HOOD", "/drawdowns/HOOD",
                                                                                   "/after-an-ipo#list"])
  end
end
