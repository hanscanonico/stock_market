# frozen_string_literal: true

require "rails_helper"
require "csv"

RSpec.describe "The list of wars and attacks as a file" do
  include ActiveSupport::Testing::TimeHelpers

  before { travel_to(Time.utc(2022, 5, 2, 22)) }

  it "gives each event with its dates, lists, source and figures, in English whatever the page's language", :aggregate_failures do
    dates = seed_war_market
    stub_war_list("september_11" => { news: dates[101] }, "iran_2026" => { news: dates[500] },
                  "hamas" => { news: dates[200], on: dates[201], lists: %w[lpl carson] })
    get "/stocks-after-wars-and-attacks.csv"

    rows = CSV.parse(response.body, headers: true)
    expect(CSV.parse(response.body).map(&:size).uniq).to eq([rows.headers.size])
    expect(response.media_type).to eq("text/csv")
    expect(response.headers["Cache-Control"]).to include("public")
    expect(rows.pluck("event")).to eq(["Al-Qaeda attacks the US", "US and Israel strike Iran", "Hamas attacks Israel"])
    expect(rows.pluck("counted")).to eq(%w[true true false])
    expect(rows[2].to_h).to include("event_date" => dates[201].iso8601, "news_date" => dates[200].iso8601,
                                    "clock_starts_at_close_of" => nil)
    expect(rows.first.to_h).to include("news_date" => dates[101].iso8601, "clock_starts_at_close_of" => dates[100].iso8601,
                                       "change_after_21_sessions" => "-9.5", "lowest_close_within_a_year" => "-10.0",
                                       "sessions_to_come_back" => "40", "lists" => "RBC Wealth Management; LPL Research")
    expect(rows[1]["change_after_252_sessions"]).to be_nil
  end

  it "answers not found without prices" do
    get "/stocks-after-wars-and-attacks.csv"

    expect(response).to have_http_status(:not_found)
  end
end
