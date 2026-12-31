# frozen_string_literal: true

require "rails_helper"

RSpec.describe ThenAndNowHelper do
  let(:service) { ThenAndNow::LineupService }

  def line(closes) = service::Line.new(symbol: "^GSPC", dates: closes.each_index.map { Date.new(2000, 1, 3) + it }, closes: closes)

  def after(older, newer: [100.0, 101, 102], locale: :en)
    lineup = service::Lineup.new(newer: line(newer), older: line(older), compared: newer.size - 1, likeness: nil,
                                 without_likeness: :short, months: nil)
    pair = ThenAndNow::Pair.new(lineup: lineup, newer_asset: nil, older_asset: nil)
    Nokogiri::HTML.fragment(I18n.with_locale(locale) { helper.then_and_now_after(pair) }).text.gsub(/\p{Zs}/, " ")
  end

  it "counts one more session in the singular, in both languages", :aggregate_failures do
    expect(after([100.0, 101, 102, 110])).to start_with("The older line kept rising for one more session: on January 6, 2000")
    expect(after([100.0, 101, 102, 110], locale: :fr)).to start_with("La courbe ancienne a encore monté pendant une séance :")
  end

  it "says the line went higher, and names the high it fell from, below an earlier higher close", :aggregate_failures do
    text = after([100.0, 150, 120, 125, 130, 100, 105])

    expect(text).to start_with("The older line went higher over the next 2 sessions, without falling 20%: on January 7, 2000")
    expect(text).to include("it was 23% below its highest close since session 2,")
    expect(after([100.0, 150, 120, 125, 130, 100, 105], locale: :fr)).to include("sous sa plus haute clôture depuis la séance 2,")
  end

  it "tells the deepest fall and the last one not made up among others, then where the line stops", :aggregate_failures do
    text = after([100.0, 101, 102, 70, 110, 80, 120, 90, 130, 95, 100])

    expect(text).to start_with("Among other rises and falls, its deepest fall took the older line 31% below its high:")
    expect(text).to include("Its last fall had not been made up where it stops: at its lowest, on January 12, 2000")
    expect(text).to end_with("Where it stops, on January 13, 2000, 10 sessions after its start, the older line stood at 0% from its start.")
    expect(after([100.0, 101, 102, 70, 110, 80, 120, 90, 130, 95, 100], locale: :fr)).to start_with("Parmi d'autres hausses et chutes,")
  end
end
