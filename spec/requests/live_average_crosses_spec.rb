# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The golden cross page at the current prices" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:last_close) { Date.new(2026, 12, 22) }

  before { travel_to(Time.utc(2026, 12, 23, 17)) }

  # With the last ten closes at +level+, 101 or 99, one at 90 or 110 would undo the last cross.
  def seed(level, symbol: "^GSPC", name: "S&P 500", closes: ([level] * 20) + ([100] * 320) + ([level] * 10))
    days = 0.step.lazy.map { |back| last_close - back }.select(&:on_weekday?).first(closes.size).reverse
    seed_asset_values(create(:index, symbol: symbol, name: name), days) { |_date, i| { open: closes[i], close: closes[i] } }
  end

  def quote(price, symbol: "^GSPC", **) = publish(live_quote(symbol, price: price, previous_close: 101.0, **))

  def answer(path = live_index_study_path("averages"))
    get path, headers: { "Accept" => "text/vnd.turbo-stream.html" }
    response.parsed_body.css("turbo-stream").to_h do |stream|
      [stream["target"], stream.at_css("template").dup.tap { |texts| texts.css("a[rel=nofollow]").unlink }.text.squish]
    end
  end

  def alert
    link = response.parsed_body.css("template a[rel=nofollow]").sole
    [link.text, link["href"][/(?<=&comparator=)\w+/]]
  end

  def crosses(...) = answer(...).select { |target, _| target.start_with?("study_now_") }.values

  it "opens at the last closes, and asks for the current prices", :aggregate_failures do
    seed(101)
    get "/golden-death-crosses", headers: { "Sec-Fetch-Dest" => "document" }

    page = response.parsed_body
    expect(page.at_css("[id^=index_now_]").text.squish).to start_with("101.00 Close Dec 22")
    expect(page.at_css("[id^=study_now_] p").text.squish).to eq("The 50-day average is 0.1% above the 200-day average, at the close of Dec 22, 2026.")
    expect(page.at_css("#live_indexes")["data-live-quotes-url-value"]).to eq("/live-indexes/averages")
    expect(enqueued_jobs.sole["arguments"].first).to eq(["^GSPC"])
  end

  it "says that the current price makes a death cross, and offers a member the alert of the next one", :aggregate_failures do
    seed(101)
    sign_in create(:user)
    quote(89.9)

    expect(answer.values).to match([start_with("89.90 Live"),
                                    "At the current price, the 50-day average falls below the 200-day average: " \
                                    "a death cross if the session ends there."])
    expect(response.headers).to include("X-Next-Update" => "30", "X-Robots-Tag" => "noindex")
    expect(alert).to eq(["Get an alert at the next death cross", "crosses_below"])
  end

  it "offers a visitor no alert, which needs an account, as the form below the index waits for the cross", :aggregate_failures do
    seed(101)
    quote(89.9)

    expect(crosses.sole).to end_with("a death cross if the session ends there.")
    expect(response.parsed_body.css("template a[rel=nofollow]")).to be_empty
  end

  it "says how far apart a price leaves the averages without a cross", :aggregate_failures do
    seed(101)
    quote(90.1)
    expect(crosses).to eq(["The 50-day average is less than 0.1% above the 200-day average, at the current price."])

    quote(202.0)
    expect(crosses).to eq(["The 50-day average is 1.7% above the 200-day average, at the current price."])
  end

  it "says the same of a fast average below the slow one, in French" do
    seed(99)
    quote(50.0)

    expect(crosses(live_index_study_path("averages", locale: :fr)).sole)
      .to match(/\ALa moyenne à 50 jours est inférieure de 0,9\s% à la moyenne à 200 jours, au cours actuel\.\z/)
  end

  it "doesn't count the last close as that of a new day", :aggregate_failures do
    seed(98, closes: ([100] * 250) + ([104] * 60) + ([98] * 25))
    get "/golden-death-crosses"
    expect(response.parsed_body.at_css("[id^=study_now_]").text).to include("above the 200-day average, at the close of Dec 22, 2026.")

    quote(98.0)
    expect(crosses.sole).to include("a death cross if the session ends there")
  end

  it "waits for the close of a day that is missing before it judges the next one" do
    seed(101)
    travel_to(Time.utc(2026, 12, 24, 17))
    publish(live_quote("^GSPC", price: 89.9, previous_close: 95.0))

    expect(crosses.sole).to end_with("above the 200-day average, at the close of Dec 22, 2026.")
  end

  it "shows a golden cross in French as the page opens" do
    seed(99, symbol: "^FCHI", name: "CAC 40")
    quote(110.1, symbol: "^FCHI")
    get "/fr/golden-death-crosses"

    expect(response.parsed_body.at_css("[id^=study_now_] p").text.squish)
      .to match(/\AAu cours actuel, la moyenne à 50 jours passe au-dessus de la moyenne à 200 jours\s: un golden cross si la séance se termine là\.\z/)
  end

  it "dates the cross once the session is over", :aggregate_failures do
    seed(101)
    sign_in create(:user)
    quote(89.9, opens_at: Time.utc(2026, 12, 23, 14, 30), closes_at: Time.utc(2026, 12, 23, 16))

    expect(crosses.sole).to start_with("Death cross on Dec 23, 2026: at that session's last price, the 50-day average fell below")
    expect(alert).to eq(["Get an alert at the next golden cross", "crosses_above"])
  end

  it "leaves the cross to the tables once its close is stored", :aggregate_failures do
    seed(101)
    seed_asset_values(Asset.find_by!(symbol: "^GSPC"), [last_close + 1]) { { open: 89.9, close: 89.9 } }
    quote(89.9)
    get "/golden-death-crosses"

    expect(response.parsed_body.at_css("[id^=study_now_]").text).to include("below the 200-day average, at the close of Dec 23, 2026.")
    expect(response.body).to include("The last cross was a death cross, on Dec 23, 2026.")
  end
end
