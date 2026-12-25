# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Runs, falls and round numbers at the current prices" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  before { travel_to(Time.utc(2026, 12, 23, 17)) }

  # One close a session, up to December 22.
  def seed(*closes, symbol: "^GSPC", name: "S&P 500")
    days = NewYorkSession.trading_days(Date.new(2025, 1, 2)..Date.new(2026, 12, 22)).last(closes.size)
    seed_asset_values(create(:index, symbol: symbol, name: name), days) { |_day, i| { open: closes[i], close: closes[i] } }
    Asset.find_by!(symbol: symbol).refresh_price_cache!
  end

  def quote(price, before, symbol: "^GSPC", **) = publish(live_quote(symbol, price: price, previous_close: before, **))
  def session_over = { at: Time.utc(2026, 12, 23, 16), closes_at: Time.utc(2026, 12, 23, 16) }

  def refreshed(study, **)
    get live_index_study_path(study, **), headers: { "Accept" => "text/vnd.turbo-stream.html" }
    streams = response.parsed_body.css("turbo-stream").select { |stream| stream["target"].start_with?("study_now_") }
    streams.map { |stream| stream.at_css("template").dup.tap { |texts| texts.css("a[rel=nofollow]").unlink }.text.squish }.sole
  end

  def alerts = response.parsed_body.css("template a[rel=nofollow]").map { |link| [link.text.squish, link["href"]] }

  { "winning-and-losing-streaks" => "streaks", "stock-market-corrections" => "corrections", "market-milestones" => "milestones",
    "intra-year-declines" => "yearly_falls", "record-highs" => "record_highs", "bear-markets" => "bear_markets" }.each do |page, study|
    it "asks for the price on /#{page}, and follows its own figures", :aggregate_failures do
      seed(*Array.new(280, 900), 1000, 790, 1000, 990)
      get "/#{page}", headers: { "Sec-Fetch-Dest" => "document" }

      expect(response.parsed_body.at_css("#live_indexes")["data-live-quotes-url-value"]).to eq("/live-indexes/#{study}")
      expect(response.parsed_body.at_css("[id^=study_now_]").text).to match(/Dec (1[78]|21|22), 2026/)
      expect(enqueued_jobs.sole["arguments"].first).to eq(["^GSPC"])
    end
  end

  it "leaves the focus on a link as its price is refreshed" do
    seed(100, 80, 100, 95)
    quote(92.0, 95.0)
    refreshed("corrections")

    expect(response.parsed_body.at_css("turbo-stream[target^=study_now_]")["method"]).to eq("morph")
  end

  describe "the run of days" do
    it "goes on with the session under way, up to the last run as long", :aggregate_failures do
      seed(100, 101, 102, 103, 100, 101, 102)
      quote(105.06, 102.0)

      expect(refreshed("streaks")).to eq("At the current price: 3 rising days in a row, up to Dec 23, 2026 (+5.1%). " \
                                         "The last run at least as long: 3 days, ended on Dec 17, 2026.")
    end

    it "starts again in the other direction", :aggregate_failures do
      seed(100, 101, 102)
      quote(99.96, 102.0)

      expect(refreshed("streaks")).to eq("At the current price: 1 falling day, on Dec 23, 2026 (−2.0%).")
    end

    it "starts after an unchanged close" do
      seed(100, 101, 101)
      quote(102.01, 101.0)

      expect(refreshed("streaks")).to eq("At the current price: 1 rising day, on Dec 23, 2026 (+1.0%).")
    end

    it "stays at the last close while the price is unchanged" do
      seed(100, 101, 102)
      quote(102.0, 102.0)

      expect(refreshed("streaks")).to start_with("At the close of Dec 22, 2026: 2 rising days in a row, up to Dec 22, 2026 (+2.0%).")
    end

    it "ends with a session that leaves the index unchanged" do
      seed(100, 101, 102)
      quote(102.0, 102.0, **session_over)

      expect(refreshed("streaks")).to be_blank
    end

    it "is dated once the session is over", :aggregate_failures do
      seed(100, 101, 102)
      quote(103.02, 102.0, **session_over)

      expect(refreshed("streaks")).to start_with("At the close of Dec 23, 2026: 3 rising days in a row, up to Dec 23, 2026 (+3.0%).")
      expect(refreshed("streaks", locale: :fr)).to start_with("À la clôture du 23 décembre 2026 : 3 séances de hausse d'affilée")
    end

    it "stays at the last close while the one before today's price is missing" do
      seed(100, 101, 102)
      quote(110.0, 108.0)
      Asset.find_by!(symbol: "^GSPC").update!(current_price_date: Date.new(2026, 12, 21))

      expect(refreshed("streaks")).to start_with("At the close of Dec 22, 2026")
    end

    it "waits for the page's own figures to have the last close" do
      seed(100, 101, 102)
      allow(Assets::StreaksService).to receive(:call).and_wrap_original do |original, **options|
        original.call(**options)&.with(last_date: Date.new(2026, 12, 21))
      end
      quote(103.02, 102.0)

      expect(refreshed("streaks")).to include("2 rising days in a row")
    end
  end

  describe "the falls of 10%" do
    it "says where the price stands, and that a close there would start one", :aggregate_failures do
      seed(100, 80, 100, 95)
      quote(92.0, 95.0)
      expect(refreshed("corrections")).to eq("No fall of 10% is under way. A new one would start with a close of 90.00 or less. " \
                                             "Since its high of Dec 21, 2026: −8.0%, at the current price.")
      expect(alerts).to eq([["Get an alert at 90.00", new_price_alert_path(asset_id: Asset.sole.id, price: 90.0)]])

      quote(90.0, 95.0)
      expect(refreshed("corrections")).to end_with("−10.0%, at the current price. A close at this price would start a new fall of 10%.")
      expect(alerts).to be_empty
    end

    it "says that a close at the high would end the fall, and not one just below", :aggregate_failures do
      seed(100, 88, 95)
      quote(99.0, 95.0)
      expect(refreshed("corrections")).to end_with("Since its high of Dec 18, 2026: −1.0%, at the current price.")
      expect(alerts.sole.first).to eq("Get an alert at 100.00")

      quote(100.0, 95.0)
      expect(refreshed("corrections")).to end_with("A close at this price would end the fall.")
    end

    it "says the same 20% above the lowest close", :aggregate_failures do
      seed(100, 50, 59)
      quote(59.9, 59.0)
      expect(refreshed("corrections")).to end_with("Since its high of Dec 18, 2026: −40.1%, at the current price.")

      quote(60.0, 59.0)
      expect(refreshed("corrections")).to end_with("−40.0%, at the current price. A close at this price would end the fall.")
    end

    it "takes a session that is over for a close, in both languages", :aggregate_failures do
      seed(100, 80, 100, 95)
      quote(89.0, 95.0, **session_over)

      expect(refreshed("corrections")).to eq("A new fall of 10% has begun. On Dec 23, 2026, the index closed 10% or more below its high of " \
                                             "Dec 21, 2026 for the first time. The fall will be over with a close of 100.00 or more. " \
                                             "Since its high of Dec 21, 2026: −11.0%, at the close of Dec 23, 2026.")
      expect(refreshed("corrections", locale: :fr)).to start_with("Une nouvelle baisse de 10 % a commencé. Le 23 décembre 2026, l'indice a clôturé")
    end

    it "ends the fall with a session that is over", :aggregate_failures do
      seed(100, 88, 95)
      quote(100.0, 95.0, **session_over)

      expect(refreshed("corrections")).to eq("The latest fall of 10% is over, with the close of Dec 23, 2026. " \
                                             "A new one would start with a close of 90.00 or less. " \
                                             "Its close of Dec 23, 2026 is the highest since the last of these falls.")
    end

    it "counts a new lowest close once the session is over, and not before", :aggregate_failures do
      seed(100, 88, 89)
      quote(85.0, 89.0)
      expect(refreshed("corrections")).to include("Its lowest close, on Dec 21, 2026, was −12.0%")
                                      .and include("a close of 100.00 or more: back at that high")

      publish(live_quote("^GSPC", price: 85.0, previous_close: 89.0, **session_over, at: Time.utc(2026, 12, 23, 17, 1)))
      expect(refreshed("corrections")).to include("Its lowest close, on Dec 23, 2026, was −15.0%")
    end

    it "lowers the close that would end the fall with a new lowest close" do
      seed(100, 60, 65)
      quote(50.0, 65.0, **session_over)

      expect(refreshed("corrections")).to include("a close of 60.00 or more")
    end

    it "starts the next fall from a close above the high", :aggregate_failures do
      seed(100, 80, 100, 110)
      quote(120.0, 110.0)
      expect(refreshed("corrections")).to include("a close of 99.00 or less")

      publish(live_quote("^GSPC", price: 120.0, previous_close: 110.0, **session_over, at: Time.utc(2026, 12, 23, 17, 1)))
      expect(refreshed("corrections")).to include("a close of 108.00 or less")
    end

    it "speaks of the price at or above the high, not of a close to come", :aggregate_failures do
      seed(100, 80, 100, 110)
      quote(110.0, 110.0)
      expect(refreshed("corrections")).to end_with("At the current price, the index is back at its high of Dec 22, 2026.")

      quote(111.1, 110.0)
      expect(refreshed("corrections")).to end_with("At the current price, the index is 1.0% above its high of Dec 22, 2026.")
    end

    it "names the first cent that starts a fall, and gives it to the alert", :aggregate_failures do
      seed(7000, 4800, 5839.65, 5800)
      quote(5255.69, 5800.0)
      expect(refreshed("corrections")).to include("a close of 5,255.68 or less").and end_with("−10.0%, at the current price.")
      expect(alerts).to eq([["Get an alert at 5,255.68", new_price_alert_path(asset_id: Asset.sole.id, price: 5255.68)]])

      quote(5255.68, 5800.0)
      expect(refreshed("corrections")).to end_with("A close at this price would start a new fall of 10%.")
    end

    it "names the first cent that ends a fall", :aggregate_failures do
      seed(2000, 1004.91, 1100)
      quote(1205.89, 1100.0)
      expect(refreshed("corrections")).to include("a close of 1,205.90 or more").and end_with("−39.7%, at the current price.")
      expect(alerts.sole.first).to eq("Get an alert at 1,205.90")

      quote(1205.9, 1100.0)
      expect(refreshed("corrections")).to end_with("A close at this price would end the fall.")
    end

    it "starts the next fall from the close that ended this one", :aggregate_failures do
      seed(100, 70, 80)
      quote(84.0, 80.0, **session_over)

      expect(refreshed("corrections")).to include("is over, with the close of Dec 23, 2026. A new one would start with a close of 75.60 or less.")
    end

    it "judges no day after a close that is missing", :aggregate_failures do
      seed(100, 80, 100, 95)
      Asset.sole.asset_values.recent.first.destroy!
      Asset.sole.refresh_price_cache!
      quote(89.0, 95.0, **session_over)

      expect(refreshed("corrections")).to start_with("No fall of 10% is under way.")
      expect(alerts).to be_empty
    end

    it "finds the price at the high or the threshold to the cent", :aggregate_failures do
      seed(5000.004, 4200.003, 4256.0)
      quote(4999.99, 4256.0)
      expect(refreshed("corrections")).to include("−0.0002%, at the current price.")

      quote(5000.0, 4256.0)
      expect(refreshed("corrections")).to end_with("At the current price, the index is back at its high of Dec 18, 2026. " \
                                                   "A close at this price would end the fall.")
    end
  end

  describe "the bear markets" do
    it "says which close would begin one, until the price is there", :aggregate_failures do
      seed(100, 80, 100, 95)
      quote(92.0, 95.0)
      expect(refreshed("bear_markets")).to eq("No bear market is under way. The next one would begin with a close of 80.00 or less, " \
                                              "20% below the high of Dec 21, 2026.")
      expect(alerts).to eq([["Get an alert at 80.00", new_price_alert_path(asset_id: Asset.sole.id, price: 80.0)]])

      quote(80.0, 95.0)
      expect(refreshed("bear_markets")).to end_with("A close at the current price would start it.")
      expect(alerts).to be_empty
    end

    it "says which close would end the one under way", :aggregate_failures do
      seed(100, 70, 75)
      quote(83.0, 75.0)
      expect(refreshed("bear_markets")).to eq("The latest bear market isn't over. On Dec 21, 2026, the index closed 20% or more below its high of " \
                                              "Dec 18, 2026 for the first time. Its lowest close, on Dec 21, 2026, was −30.0% from that high. " \
                                              "The bear market will end with a close of 84.00 or more.")

      quote(84.0, 75.0)
      expect(refreshed("bear_markets")).to end_with("A close at the current price would end it.")
    end

    it "takes a session that is over for a close, in both languages", :aggregate_failures do
      seed(100, 80, 100, 95)
      quote(79.0, 95.0, **session_over)

      expect(refreshed("bear_markets")).to eq("A new bear market has begun, with the close of Dec 23, 2026. It will end with a close of 94.80 or more.")
      expect(refreshed("bear_markets", locale: :fr)).to start_with("Un nouveau marché baissier a commencé, avec la clôture du 23 décembre 2026.")
      expect(alerts.sole.first).to match(/\ARecevoir une alerte à 94,80\z/)
    end

    it "dates the high of a session that has just ended above it", :aggregate_failures do
      seed(100, 80, 100, 110)
      quote(120.0, 110.0, **session_over)

      expect(refreshed("bear_markets")).to end_with("a close of 96.00 or less, 20% below the high of Dec 23, 2026.")
    end
  end

  describe "the next round number" do
    it "is as far as the current price is from it" do
      seed(900, 1000, 1900)
      quote(1950.0, 1900.0)

      expect(refreshed("milestones")).to eq("It has never closed above 2,000 points, 2.6% higher than the current price.")
      expect(alerts).to eq([["Get an alert at 2,000 points", new_price_alert_path(asset_id: Asset.sole.id, price: 2000.0)]])
    end

    it "can be behind the price before any close is" do
      seed(900, 1000, 1900)
      quote(2010.0, 1900.0)

      expect(refreshed("milestones")).to eq("It is above 2,000 points at the current price, and has never closed that high.")
      expect(alerts).to be_empty
    end

    it "is passed by the last price of a session that is over", :aggregate_failures do
      seed(900, 1000, 1900)
      quote(2010.0, 1900.0, **session_over)

      expect(refreshed("milestones")).to eq("It closed above 2,000 points on Dec 23, 2026, for the first time.")
      expect(refreshed("milestones", locale: :fr)).to eq("Il a clôturé au-dessus de 2 000 points le 23 décembre 2026, pour la première fois.")
    end
  end

  describe "Bitcoin's next round number" do
    it "counts the close of the day before, stored ten hours late", :aggregate_failures do
      travel_to(Time.utc(2026, 12, 23, 5))
      crypto = create(:crypto, symbol: "BTC-USD", name: "Bitcoin")
      seed_asset_values(crypto, [Date.new(2026, 12, 20), Date.new(2026, 12, 21)]) { |_day, i| { close: [9_000, 19_000][i] } }
      crypto.refresh_price_cache!
      publish(live_quote("BTC-USD", price: 19_900.0, previous_close: 20_500.0, at: Time.utc(2026, 12, 23, 4, 59),
                                    opens_at: Time.utc(2026, 12, 23), closes_at: Time.utc(2026, 12, 23, 23, 59)))

      expect(refreshed("milestones")).to eq("It has never closed above $30,000, 50.8% higher than the current price.")
    end
  end

  describe "the highest close" do
    it "is the one of a session that ended above it, and not of one under way", :aggregate_failures do
      seed(*Array.new(280, 900), 1000, 990)
      quote(1010.0, 990.0)
      expect(refreshed("record_highs")).to eq("Highest close: 1,000.00, on Dec 21, 2026.")
      expect(alerts).to be_empty

      publish(live_quote("^GSPC", price: 1010.0, previous_close: 990.0, **session_over, at: Time.utc(2026, 12, 23, 17, 1)))
      expect(refreshed("record_highs")).to eq("Highest close: 1,010.00, on Dec 23, 2026.")
    end
  end

  describe "the key figures" do
    def figures(date = "Dec 23, 2026", **)
      get live_statistics_path(**), headers: { "Accept" => "text/vnd.turbo-stream.html" }
      table = response.parsed_body.at_css("turbo-stream[target=statistics_now] template")
      expect(table.at_css("thead").text.squish).to end_with(date)
      table.css("tbody tr").map { |row| row.css("td").map { |cell| cell.text.squish }.join(" | ") }
    end

    it "asks for the prices on /index-statistics, and shows the last closes", :aggregate_failures do
      seed(*([100] * 260), 90, 120)
      get "/index-statistics", headers: { "Sec-Fetch-Dest" => "document" }

      expect(response.parsed_body.at_css("#live_indexes")["data-live-quotes-url-value"]).to eq("/live-statistics")
      expect(response.parsed_body.css("#statistics_now td").map { |cell| cell.text.squish }).to eq(["0.0% Dec 22, 2026", "1 rise +33.3%", "+20.0% 2026"])
    end

    it "stands at the current prices, on either side of the record", :aggregate_failures do
      seed(*([100] * 260), 90, 120)
      quote(114.0, 120.0)
      expect(figures).to eq(["−5.0% Dec 22, 2026", "1 fall −5.0%", "+14.0% 2026"])
      expect(response.headers).to include("X-Next-Update" => "30", "X-Robots-Tag" => "noindex")

      quote(126.0, 120.0)
      expect(figures).to eq(["+5.0% Dec 22, 2026", "2 rises +40.0%", "+26.0% 2026"])
      expect(figures("23 déc. 2026", locale: :fr).second).to eq("2 hausses +40,0 %")
    end

    it "refreshes the lines of the current prices too" do
      seed(*([100] * 260), 90, 120)
      quote(126.0, 120.0)
      figures

      expect(response.parsed_body.at_css("turbo-stream[target^=index_now_] template").text.squish).to start_with("126.00 Live")
    end

    it "dates a run that a missing close has stopped", :aggregate_failures do
      travel_to(Time.utc(2026, 12, 24, 17))
      seed(*([100] * 260), 90, 120)
      quote(126.0, 125.0)
      expect(figures("Dec 24, 2026")).to eq(["+5.0% Dec 22, 2026", "1 rise +33.3% Dec 22, 2026", "+26.0% 2026"])
    end

    it "opens the new year with its first session" do
      travel_to(Time.utc(2027, 1, 4, 17))
      seed(*([100] * 260), 90, 120)
      quote(126.0, 120.0)

      expect(figures("Jan 4, 2027").third).to eq("+5.0% 2027")
    end

    it "keeps an index without a quote at its last close, under its own date", :aggregate_failures do
      seed(*([10_000] * 260), 9_000, 12_000, symbol: "^FCHI", name: "CAC 40")
      seed(*([100] * 260), 90, 120)
      publish(live_quote("^GSPC", price: 126.0, previous_close: 120.0), asked: %w[^GSPC ^FCHI])

      expect(figures("CAC 40 Dec 22, 2026")).to eq(["+5.0% Dec 22, 2026 | 0.0% Dec 22, 2026", "2 rises +40.0% | 1 rise +33.3%",
                                                    "+26.0% 2026 | +20.0% 2026"])
    end

    it "leaves the table as it is until the last quote has come", :aggregate_failures do
      seed(*([10_000] * 260), 9_000, 12_000, symbol: "^FCHI", name: "CAC 40")
      seed(*([100] * 260), 90, 120)
      quote(126.0, 120.0)
      get live_statistics_path, headers: { "Accept" => "text/vnd.turbo-stream.html" }

      expect(response.parsed_body.css("turbo-stream").pluck("target")).to all(start_with("index_now_")).and(be_present)
    end

    it "leaves the table as it is while a quote is on its way", :aggregate_failures do
      seed(*([100] * 260), 90, 120)
      allow(LiveQuotes::Board).to receive(:expected?).and_return(true)
      get live_statistics_path, headers: { "Accept" => "text/vnd.turbo-stream.html" }

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("statistics_now")
    end
  end

  describe "the change of the year" do
    it "goes on to the current price" do
      seed(*([100] * 260), 120)
      quote(126.0, 120.0)

      expect(refreshed("yearly_falls")).to eq("Since the end of 2025: +26.0%, at the current price.")
    end

    it "is that of the next year from its first session on", :aggregate_failures do
      travel_to(Time.utc(2027, 1, 4, 17))
      seed(*([100] * 260), 120)
      get "/intra-year-declines"
      expect(response.parsed_body.at_css("[id^=study_now_]").text.squish).to eq("Since the end of 2025: +20.0%, at the close of Dec 22, 2026.")

      quote(126.0, 120.0)
      expect(refreshed("yearly_falls")).to eq("Since the end of 2026: +5.0%, at the current price.")
    end
  end
end
