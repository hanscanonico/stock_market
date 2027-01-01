# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArenaSinceTheBookHelper do
  it "counts none, some or all of them, then those about level, as the figures stand", :aggregate_failures do
    expect(helper.arena_book_count("since", 0, 8, level: 0))
      .to eq("Since the book, letter or article that made each one known, none of these 8 famous strategies has done better than the S&P 500.")
    expect(helper.arena_book_count("since", 2, 8, level: 1)).to include("2 of these 8 famous strategies have done better than the S&P 500, and 1 about as well.")
    expect(helper.arena_book_count("since", 8, 8, level: 0)).to include("all 8 of these famous strategies have done better")
    expect(helper.arena_book_count("before", 1, 5, level: 3))
      .to eq("Before it, 1 of the 5 with five years of prices or more had, and 3 had done about as well.")
  end

  it "counts in French", :aggregate_failures do
    I18n.with_locale(:fr) do
      expect(helper.arena_book_count("since", 0, 8, level: 0)).to include("aucune de ces 8 stratégies célèbres n'a fait mieux que le S&P 500.")
      expect(helper.arena_book_count("since", 2, 8, level: 0)).to include("2 de ces 8 stratégies célèbres ont fait mieux")
    end
  end

  it "gives a year's return to the tenth of a point, signed, without a minus before nothing", :aggregate_failures do
    expect([helper.arena_book_rate(7.25), helper.arena_book_rate(-0.04), helper.arena_book_rate(-3.96)]).to eq(["+7.3%", "0.0%", "-4.0%"])
    expect(helper.arena_book_rate(nil)).to eq("—")
    I18n.with_locale(:fr) { expect(helper.arena_book_rate(7.25).squish).to eq("+7,3 %") }
  end

  it "reads the chart's line as a lead or a lag on the S&P 500", :aggregate_failures do
    expect([helper.arena_book_lead(112.4), helper.arena_book_lead(61), helper.arena_book_lead(99.6)])
      .to eq(["12% ahead of the S&P 500", "39% behind the S&P 500", "level with the S&P 500"])
    expect([helper.arena_book_level(100), helper.arena_book_level(150), helper.arena_book_level(80)]).to eq(["0%", "+50%", "-20%"])
  end
end
