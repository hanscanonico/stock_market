# frozen_string_literal: true

require "rails_helper"

RSpec.describe ThenAndNow::Question do
  before { create(:index, symbol: "^IXIC") }

  def question(symbol: "^IXIC", start: "2022-11-30", other: "1995-08-09")
    described_class.new(symbol: symbol, start: start, other: other)
  end

  it "takes the later day for the newer line, in either order", :aggregate_failures do
    [question, question(start: "1995-08-09", other: "2022-11-30")].each do |asked|
      expect(asked.problem).to be_nil
      expect([asked.newer, asked.older]).to eq([ThenAndNow::Start.on("^IXIC", Date.new(2022, 11, 30)),
                                                ThenAndNow::Start.on("^IXIC", Date.new(1995, 8, 9))])
    end
  end

  it "finds a symbol written in lower case" do
    create(:stock, symbol: "NVDA")

    expect(question(symbol: "nvda").asset.symbol).to eq("NVDA")
  end

  it "says what is wrong with what was asked", :aggregate_failures do
    create(:interest_rate, symbol: "^TNX")

    expect(question(other: "").problem).to eq(:incomplete)
    expect(question(symbol: "NOPE").problem).to eq(:unknown_asset)
    expect(question(symbol: "^TNX").problem).to eq(:unknown_asset)
    expect(question(symbol: "^IX\0IC").problem).to eq(:unknown_asset)
    expect(question(start: "2022-02-30").problem).to eq(:invalid_date)
    expect(question(start: "30/11/2022").problem).to eq(:invalid_date)
    expect(question(start: Date.tomorrow.iso8601).problem).to eq(:future)
    expect(question(start: Date.current.iso8601).problem).to be_nil
    expect(question(other: "2022-11-30").problem).to eq(:same_day)
  end

  it "is asked once any field is filled in", :aggregate_failures do
    expect(question(symbol: nil, start: nil, other: nil)).not_to be_asked
    expect(question(symbol: nil, start: nil)).to be_asked
  end
end
