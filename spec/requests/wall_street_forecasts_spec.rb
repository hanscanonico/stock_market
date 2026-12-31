# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Wall Street's forecasts at the current price" do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  # 10% a year to 2025, which ends at 7,500.
  def seed(last:, close:)
    closes = (1948..2025).to_h { |year| [Date.new(year, 12, 31), 7_500 / (1.1**(2025 - year))] }.merge(last => close)
    index = create(:index, symbol: "^GSPC", name: "S&P 500")
    seed_asset_values(index, closes.keys) { |day, _i| { open: closes[day], close: closes[day] } }
    index.refresh_price_cache!
  end

  def refreshed
    get live_index_study_path("wall_street_forecasts"), headers: { "Accept" => "text/vnd.turbo-stream.html" }
    stream = response.parsed_body.css("turbo-stream").find { |each| each["target"].start_with?("study_now_") }
    Nokogiri::HTML.fragment(stream.at_css("template").inner_html)
  end

  def gaps(fragment) = fragment.css("tbody tr").map { |row| row.css("td").last.text.squish }

  it "counts the targets that the price has passed, during the year's last session", :aggregate_failures do
    travel_to(Time.utc(2026, 12, 31, 17))
    seed(last: Date.new(2026, 12, 30), close: 7_500)
    publish(live_quote("^GSPC", price: 8_300.0, previous_close: 7_500.0))

    now = refreshed
    expect(now.text.squish).to include("The S&P 500 is at +10.7% for 2026, at the current price. " \
                                       "The S&P 500 is at or above 4 of the 12 targets, at the current price.")
    expect(gaps(now).first(4)).to eq(["−6.0% passed", "−1.2% passed", "−1.2% passed", "0.0% passed"])
    expect(gaps(now).fifth).to eq("+1.2%")
  end

  it "follows the new year from its first session, against the last close of the old one", :aggregate_failures do
    travel_to(Time.utc(2027, 1, 4, 17))
    seed(last: Date.new(2026, 12, 31), close: 8_000)
    publish(live_quote("^GSPC", price: 7_900.0, previous_close: 8_000.0))

    now = refreshed
    expect(now.text.squish).to include("The S&P 500 is at or above 1 of the 12 targets, at the current price.")
    expect(now.css("tbody tr").first.css("td").map { |cell| cell.text.squish }).to eq(["7,800", "−2.5%", "−1.3% passed"])
  end
end
