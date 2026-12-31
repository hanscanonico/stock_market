# frozen_string_literal: true

require "rails_helper"

RSpec.describe Retirable do
  include ActiveSupport::Testing::TimeHelpers

  before { travel_to(Time.utc(2026, 12, 24, 18)) }

  def last_priced(symbol, on) = create(:stock, symbol: symbol, current_price_date: on)

  {
    "a symbol that left the lists and has an old price" => ["HOLX", "2026-04-07", true],
    "a company bought for cash, from the day the deal closed" => ["MKTX", "2026-12-21", true],
    "a listed symbol during an outage" => ["AAPL", "2026-11-02", false],
    "a symbol outside the lists whose last price is ten days old" => ["SYMX", "2026-12-14", false],
    "a symbol outside the lists with a recent price" => ["SYMX", "2026-12-23", false],
    "a symbol without a price yet" => ["SYMX", nil, false]
  }.each do |situation, (symbol, date, retired)|
    it "#{retired ? 'retires' : 'keeps'} #{situation}", :aggregate_failures do
      asset = last_priced(symbol, date)

      expect(asset.retired?).to be(retired)
      expect(Asset.retired.exists?(asset.id)).to be(retired)
      expect(Asset.still_quoted.exists?(asset.id)).to be(!retired)
    end
  end

  it "keeps a company until the day its takeover closes", :aggregate_failures do
    travel_to(Time.utc(2026, 12, 17, 18))

    expect(last_priced("MKTX", "2026-12-16")).not_to be_retired
    expect(Asset.retired).to be_empty
  end
end
