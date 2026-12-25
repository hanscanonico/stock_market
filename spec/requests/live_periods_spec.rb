# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Periods under way at the current prices" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  before { travel_to(Time.utc(2026, 12, 23, 17)) }

  # Up 20% since the end of 2024, 2025 and October, and 50% since the end of September.
  def seed(symbol: "^GSPC", name: "S&P 500", last: Date.new(2026, 12, 22))
    september = Date.new(2026, 9, 1).all_month
    closes = NewYorkSession.trading_days(Date.new(2022, 1, 3)..last).index_with { |day| september.cover?(day) ? 80 : 100 }
    closes[last] = 120
    seed_asset_values(create(:index, symbol: symbol, name: name), closes.keys) { |day, _i| { open: closes[day], close: closes[day] } }
    Asset.find_by!(symbol: symbol).refresh_price_cache!
  end

  def store_close(day, close)
    index = Asset.find_by!(symbol: "^GSPC")
    seed_asset_values(index, [day]) { { open: close, close: close } }
    index.refresh_price_cache!
  end

  def quote(price, symbol: "^GSPC", previous_close: 120.0, **) = publish(live_quote(symbol, price: price, previous_close: previous_close, **))

  def refreshed(study)
    get live_index_study_path(study), headers: { "Accept" => "text/vnd.turbo-stream.html" }
    streams = response.parsed_body.css("turbo-stream").select { |stream| stream["target"].start_with?("study_now_") }
    streams.map { |stream| stream.at_css("template").text.squish }
  end

  def shown(path)
    get path
    response.parsed_body.at_css("[id^=study_now_]").text.squish
  end

  it "carries each period on to the current price", :aggregate_failures do
    seed
    quote(126.0)

    expect(refreshed("presidents")).to eq(["Donald Trump, in office since Jan 20, 2025: +26.0%, at the current price."])
    expect(refreshed("fed_chairs")).to eq(["Kevin Warsh, in office since May 22, 2026: +26.0%, at the current price."])
    expect(refreshed("half_years")).to eq(["From November 2026 to April 2027: +26.0%, at the current price."])
    expect(refreshed("quarters")).to eq(["Q4 2026: +57.5%, at the current price."])
    expect(refreshed("presidential_cycles")).to eq(["The S&P 500 is at +26.0% for 2026, at the current price."])
    expect(refreshed("super_bowls")).to eq(["The S&P 500 is at +26.0% for 2026, at the current price."])
  end

  describe "the month and the year-end rally" do
    it "carries both on to the current price", :aggregate_failures do
      seed(last: Date.new(2026, 12, 28))
      travel_to(Time.utc(2026, 12, 29, 17))
      quote(126.0)

      expect(refreshed("calendar_months")).to eq(["December 2026: +26.0%, at the current price. " \
                                                  "Year-end rally, from Dec 24, 2026 to Jan 5, 2027: +26.0%, at the current price."])
    end

    it "counts the last session of a month in it" do
      seed(last: Date.new(2026, 12, 30))
      travel_to(Time.utc(2026, 12, 31, 17))
      quote(126.0)

      expect(refreshed("calendar_months").sole).to start_with("December 2026: +26.0%, at the current price.")
    end

    it "starts the rally with its first session, from the close before it", :aggregate_failures do
      seed(last: Date.new(2026, 12, 23))
      expect(shown("/returns-by-month")).to eq("December 2026: +20.0%, at the close of Dec 23, 2026.")

      travel_to(Time.utc(2026, 12, 24, 17))
      quote(126.0)
      expect(shown("/fr/returns-by-month")).to eq("Décembre 2026 : +26,0 %, au cours actuel. " \
                                                  "Rallye de fin d'année, du 24 décembre 2026 au 5 janvier 2027 : +5,0 %, au cours actuel.")
    end

    it "carries the rally into January, and leaves it to its table once it is over", :aggregate_failures do
      seed(last: Date.new(2027, 1, 4))
      travel_to(Time.utc(2027, 1, 5, 17))
      quote(126.0)
      expect(shown("/returns-by-month")).to eq("January 2027: +26.0%, at the current price. " \
                                               "Year-end rally, from Dec 24, 2026 to Jan 5, 2027: +26.0%, at the current price.")

      travel_to(Time.utc(2027, 1, 6, 12))
      store_close(Date.new(2027, 1, 5), 126)
      expect(shown("/returns-by-month")).to eq("January 2027: +26.0%, at the close of Jan 5, 2027.")
      expect(response.parsed_body.css("table").last.at_css("tbody tr").text.squish).to eq("2026–2027 +26.0%")
    end
  end

  describe "the start of the year" do
    before do
      travel_to(Time.utc(2027, 1, 2, 12))
      seed(last: Date.new(2026, 12, 31))
    end

    it "opens January and its first five sessions with the first price of the year", :aggregate_failures do
      expect(shown("/january-barometer")).to be_empty
      expect(shown("/returns-by-month")).to eq("December 2026: +20.0%, at the close of Dec 31, 2026. Year-end rally, " \
                                               "from Dec 24, 2026 to Jan 5, 2027: +20.0%, at the close of Dec 31, 2026.")
      travel_to(Time.utc(2027, 1, 4, 17))
      quote(126.0)

      expect(refreshed("january_barometers")).to eq(["First five sessions of 2027, from Jan 4, 2027 to Jan 8, 2027: +5.0%, at the current price."])
      expect(refreshed("calendar_months").sole).to start_with("January 2027: +5.0%, at the current price.")
    end

    it "gives January alone from the sixth session to its first figure in the table", :aggregate_failures do
      NewYorkSession.trading_days(Date.new(2027, 1, 4)..Date.new(2027, 1, 28)).each { |day| store_close(day, 132) }
      travel_to(Time.utc(2027, 1, 30, 2))

      expect(shown("/january-barometer")).to eq("January 2027: +10.0%, at the close of Jan 28, 2027.")
      store_close(Date.new(2027, 1, 29), 132)
      expect(shown("/january-barometer")).to be_empty
      expect(response.body).to include("2027: +10.0% over the first five sessions, +10.0% in January.")
    end
  end

  it "opens at the last close, asks for the price, and shows where the index stands", :aggregate_failures do
    seed
    get "/returns-by-quarter", headers: { "Sec-Fetch-Dest" => "document" }

    page = response.parsed_body
    expect(page.at_css("[id^=study_now_]").text.squish).to eq("Q4 2026: +50.0%, at the close of Dec 22, 2026.")
    expect(page.at_css("[id^=index_now_]").text.squish).to start_with("120.00 Close Dec 22")
    expect(page.at_css("#live_indexes")["data-live-quotes-url-value"]).to eq("/live-indexes/quarters")
    expect(enqueued_jobs.sole["arguments"].first).to eq(["^GSPC"])
  end

  it "dates the last price of a session that is over" do
    seed
    quote(126.0, opens_at: Time.utc(2026, 12, 23, 14, 30), closes_at: Time.utc(2026, 12, 23, 16))

    expect(refreshed("quarters")).to eq(["Q4 2026: +57.5%, at the close of Dec 23, 2026."])
  end

  it "opens the next period with its first session", :aggregate_failures do
    seed(last: Date.new(2026, 12, 31))
    travel_to(Time.utc(2027, 1, 4, 17))
    quote(126.0)

    expect(refreshed("quarters")).to eq(["Q1 2027: +5.0%, at the current price."])
    expect(refreshed("half_years")).to eq(["From November 2026 to April 2027: +26.0%, at the current price."])
  end

  it "counts a quarter and a year among the finished ones from their last close on", :aggregate_failures do
    travel_to(Time.utc(2027, 1, 1, 12))
    seed(last: Date.new(2026, 12, 30))
    get "/returns-by-quarter"
    expect(response.body).to include("+50.0*", "+20.0*", "* Up to the close of Dec 30, 2026.")

    store_close(Date.new(2026, 12, 31), 120)
    expect(shown("/returns-by-quarter")).to eq("Q4 2026: +50.0%, at the close of Dec 31, 2026.")
    expect(response.body).to include("+50.0<", "+20.0<")
    expect(response.body).not_to match(/\d\*|Up to the close/)
  end

  it "counts the last session of a period", :aggregate_failures do
    seed(last: Date.new(2026, 12, 30))
    travel_to(Time.utc(2026, 12, 31, 17))
    quote(126.0)

    expect(refreshed("quarters")).to eq(["Q4 2026: +57.5%, at the current price."])
    expect(refreshed("presidential_cycles")).to eq(["The S&P 500 is at +26.0% for 2026, at the current price."])
  end

  it "counts a half-year to the end of its last month", :aggregate_failures do
    seed(last: Date.new(2027, 4, 29))
    travel_to(Time.utc(2027, 4, 30, 17))
    quote(126.0)
    expect(refreshed("half_years")).to eq(["From November 2026 to April 2027: +26.0%, at the current price."])

    store_close(Date.new(2027, 4, 30), 126)
    expect(shown("/sell-in-may")).to eq("From November 2026 to April 2027: +26.0%, at the close of Apr 30, 2027.")
    travel_to(Time.utc(2027, 5, 3, 17))
    quote(132.3, previous_close: 126.0)
    expect(refreshed("half_years")).to eq(["From May 2027 to October 2027: +5.0%, at the current price."])
  end

  it "follows the price past a session whose close is missing" do
    seed(last: Date.new(2026, 12, 21))
    publish(live_quote("^GSPC", price: 126.0, previous_close: 150.0))

    expect(refreshed("quarters")).to eq(["Q4 2026: +57.5%, at the current price."])
  end

  it "never multiplies a change by the price of a newer close" do
    seed
    index = Asset.find_by!(symbol: "^GSPC")
    index.update_column(:last_synced_at, 1.hour.ago)
    get "/returns-by-quarter"
    seed_asset_values(index, [Date.new(2026, 12, 23)]) { { open: 132, close: 132 } }
    index.refresh_price_cache!
    travel_to(Time.utc(2026, 12, 24, 16))
    quote(132.0)

    expect(shown("/returns-by-quarter")).to eq("Q4 2026: +50.0%, at the close of Dec 22, 2026.")
  end

  it "gives the turn of the month its dates, then its change", :aggregate_failures do
    seed(last: Date.new(2026, 12, 30))
    [Time.utc(2026, 12, 30, 23), Time.utc(2026, 12, 31, 12)].each do |time|
      travel_to(time)
      expect(shown("/turn-of-the-month")).to eq("The next turn of the month runs from Dec 31, 2026 to Jan 6, 2027.")
    end

    travel_to(Time.utc(2026, 12, 31, 17))
    quote(126.0)
    expect(refreshed("month_turns")).to eq(["Turn of the month, from Dec 31, 2026 to Jan 6, 2027: +5.0%, at the current price."])
    expect(shown("/fr/turn-of-the-month")).to eq("Changement de mois, du 31 décembre 2026 au 6 janvier 2027 : " \
                                                 "+5,0 %, au cours actuel.")
  end

  it "no longer announces a turn that has begun, even if the close before it is missing", :aggregate_failures do
    seed(last: Date.new(2026, 12, 29))
    travel_to(Time.utc(2026, 12, 31, 17))
    quote(126.0)
    expect(refreshed("month_turns")).to eq([""])

    Flipper.disable(:live_quotes)
    expect(shown("/turn-of-the-month")).to eq("The next turn of the month runs from Dec 31, 2026 to Jan 6, 2027.")
    travel_to(Time.utc(2027, 1, 1, 12))
    expect(shown("/turn-of-the-month")).to be_empty
  end

  it "compares small and large companies from the first price of January to the first close of February", :aggregate_failures do
    travel_to(Time.utc(2026, 12, 31, 23))
    seed(last: Date.new(2026, 12, 31))
    seed(symbol: "^RUT", name: "Russell 2000", last: Date.new(2026, 12, 31))
    get "/january-effect"
    expect(response.parsed_body.at_css("[id^=study_now_], #live_indexes")).to be_nil

    travel_to(Time.utc(2027, 1, 4, 17))
    quote(126.0)
    quote(132.0, symbol: "^RUT")
    expect(refreshed("january_effects")).to eq(["January 2027: +10.0%, at the current price.", "January 2027: +5.0%, at the current price."])
  end

  it "follows the CAC 40 up to the first round of the election", :aggregate_failures do
    travel_to(Time.utc(2027, 4, 15, 15))
    seed(symbol: "^FCHI", name: "CAC 40", last: Date.new(2027, 4, 14))
    quote(126.0, symbol: "^FCHI")
    expect(refreshed("elections")).to eq(["Since Oct 16, 2026, six months before the first round, the CAC 40 is at +26.0%, at the current price."])

    travel_to(Time.utc(2027, 4, 19, 15))
    quote(126.0, symbol: "^FCHI")
    expect(refreshed("elections").sole).to end_with("the CAC 40 is at +20.0%, at the close of Apr 14, 2027.")
  end

  it "leaves the year of the last Super Bowl to its table once it is over", :aggregate_failures do
    seed(last: Date.new(2026, 12, 31))
    travel_to(Time.utc(2027, 1, 4, 17))
    quote(126.0)
    get "/super-bowl-indicator"

    expect(response.parsed_body.at_css("[id^=study_now_], #live_indexes")).to be_nil
    expect(response.parsed_body.css("table").last.at_css("tbody tr").text.squish).to eq("2026 Seattle Seahawks NFC +20.0% right")
  end

  it "speaks French", :aggregate_failures do
    seed(symbol: "^FCHI", name: "CAC 40")
    quote(126.0, symbol: "^FCHI")

    expect(shown("/fr/sell-in-may")).to eq("De novembre 2026 à avril 2027 : +26,0 %, au cours actuel.")
    expect(shown("/fr/returns-by-quarter")).to eq("T4 2026 : +57,5 %, au cours actuel.")
  end

  it "stays on the closes with the switch off", :aggregate_failures do
    seed
    quote(126.0)
    Flipper.disable(:live_quotes)

    expect(shown("/stocks-by-president")).to eq("Donald Trump, in office since Jan 20, 2025: +20.0%, at the close of Dec 22, 2026.")
    expect(response.parsed_body.at_css("#live_indexes")).to be_nil
  end
end
