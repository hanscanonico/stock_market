# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The pages of big days at the current prices" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:asset) { Asset.find_by!(symbol: "^GSPC") }
  let(:last) { asset.current_price.to_f }

  before { travel_to(Time.utc(2026, 12, 23, 17)) }

  # Ten rises and eleven falls of 3% late in 2025, then calm but for +moves+, in percent.
  def seed(symbol: "^GSPC", name: "S&P 500", **moves)
    changes = ([3, -3] * 11) + Array.new(278, 0)
    days = 0.step.lazy.map { |back| Date.new(2026, 12, 22) - back }.select(&:on_weekday?).first(changes.size).reverse
    moves.each { |day, change| changes[days.index(Date.parse(day.to_s))] = change }
    close = 100.0
    closes = changes.map { |change| close *= 1 + (change / 100.0) }
    seed_asset_values(create(:index, symbol: symbol, name: name), days) { |_date, i| { open: closes[i], close: closes[i] } }
  end

  def move(percent, **) = publish(live_quote("^GSPC", price: last * (1 + (percent / 100.0)), previous_close: last, **))

  def now(study)
    get live_index_study_path(study), headers: { "Accept" => "text/vnd.turbo-stream.html" }
    response.parsed_body.css("turbo-stream[target^=study_now_] template").sole.text.squish
  end

  { "/big-daily-moves" => "daily_moves", "/best-and-worst-days" => "extremes" }.each do |path, study|
    it "follows the indexes on #{path}", :aggregate_failures do
      seed
      get path, headers: { "Sec-Fetch-Dest" => "document" }

      page = response.parsed_body
      expect(page.at_css("[id^=index_now_]").text.squish).to include("Close Dec 22, 2026")
      expect(page.at_css("[id^=study_now_]").text).to be_blank
      expect(page.at_css("#live_indexes")["data-live-quotes-url-value"]).to eq("/live-indexes/#{study}")
      expect(enqueued_jobs.sole["arguments"].first).to eq(["^GSPC"])
    end
  end

  context "with a fall of 4% after one of 6% in March" do
    before { seed("2026-03-10": -6, "2026-06-10": 4.5) }

    it "says how many such days the year would have, and names the last fall as large" do
      move(-4)

      expect(now("daily_moves")).to eq("If the day ended here, it would be its largest one-day fall since Mar 10, 2026 (−6.00%). " \
                                       "With this change, 2026 would have 3 days of 3% or more.")
    end

    it "says where it would stand among the worst days" do
      move(-4)

      expect(now("extremes")).to end_with("This change would rank number 2 among the index's 10 worst days since 2025.")
    end

    it "says it of the session that is over, until the tables have it", :aggregate_failures do
      move(-4, opens_at: Time.utc(2026, 12, 23, 14, 30), closes_at: Time.utc(2026, 12, 23, 16))

      expect(now("daily_moves")).to end_with("With this change, 2026 has 3 days of 3% or more. The figures below will count it once the close is in, overnight.")
      expect(now("extremes")).to include("This change ranks number 2 among the index's 10 worst days since 2025. The tables below")
    end
  end

  it "places a rise among the best days, whatever the falls", :aggregate_failures do
    seed("2025-12-30": -6)
    move(3.5)

    expect(now("extremes")).to end_with("This change would rank number 1 among the index's 10 best days since 2025.")
    expect(now("daily_moves")).to end_with("With this change, 2026 would have its first day of 3% or more.")
  end

  it "counts the exact change, before rounding", :aggregate_failures do
    seed("2026-06-10": 2.5)
    move(1.9999)
    expect(now("daily_moves")).to end_with("2026 would have 2 days of 1% or more.")

    move(2.0001)
    expect(now("daily_moves")).to end_with("2026 would have 2 days of 2% or more.")
  end

  it "starts the count of a new year at its first session", :aggregate_failures do
    seed("2026-12-22": 1.5)
    travel_to(Time.utc(2027, 1, 4, 17))
    seed_asset_values(asset, [Date.new(2026, 12, 31)]) { { close: last } }
    asset.refresh_price_cache!
    move(1.5)

    expect(now("daily_moves")).to end_with("With this change, 2027 would have its first day of 1% or more.")
  end

  it "counts a day from the close before it, even if that one is missing here", :aggregate_failures do
    seed
    travel_to(Time.utc(2026, 12, 24, 17))
    before = last * 0.9992
    publish(live_quote("^GSPC", price: before * 0.9905, previous_close: before))

    expect(now("daily_moves")).to be_blank
  end

  it "says nothing on a calm day", :aggregate_failures do
    seed
    move(0.4)

    expect(now("daily_moves")).to be_blank
    expect(now("extremes")).to be_blank
  end

  it "speaks French as the page opens", :aggregate_failures do
    seed("2026-03-10": -6)
    move(-4)

    get "/fr/big-daily-moves"
    expect(response.parsed_body.at_css("[id^=study_now_]").text.squish).to match(/Avec cette variation, 2026 compterait 2 séances à 3\s% ou plus\.\z/)
    get "/fr/best-and-worst-days"
    expect(response.parsed_body.at_css("[id^=study_now_]").text.squish).to match(/Cette variation se classerait n°\s2 parmi les 10 pires séances de l'indice depuis 2025\.\z/)
  end

  it "knows no other page" do
    get "/live-indexes/anything"

    expect(response).to have_http_status(:not_found)
  end
end
