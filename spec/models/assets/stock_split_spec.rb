# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::StockSplit do
  def split(ratio) = described_class.from_ratio(BigDecimal(ratio))

  it "reads a whole ratio as new shares for each old one", :aggregate_failures do
    expect(split("10")).to have_attributes(new_shares: 10, old_shares: 1, reverse?: false)
    expect(split("2")).to have_attributes(new_shares: 2, old_shares: 1)
    expect(split("1.5")).to have_attributes(new_shares: 3, old_shares: 2, reverse?: false)
  end

  it "reads a reverse split despite its rounding to four decimals", :aggregate_failures do
    { "0.3333" => 3, "0.2" => 5, "0.125" => 8, "0.0435" => 23, "0.01" => 100 }.each do |ratio, old_shares|
      expect(split(ratio)).to have_attributes(new_shares: 1, old_shares: old_shares, reverse?: true)
    end
  end

  it "refuses the ratios of spin-offs, of combined events and of splits too large to read", :aggregate_failures do
    %w[1.281 1.973 6.665 2.793 1 0.9535 0.4 0.0046 0].each { |ratio| expect(split(ratio)).to be_nil, "accepted #{ratio}" }
  end

  it "tells closes already rescaled from those that still jump by the ratio", :aggregate_failures do
    { "10" => [100, 1000], "1.5" => [100, 150], "0.2" => [100, 20] }.each do |ratio, (rescaled, original)|
      [BigDecimal(90), BigDecimal(110)].each do |close|
        expect(split(ratio)).to be_rescaled(close_before: rescaled, close: close)
        expect(split(ratio)).not_to be_rescaled(close_before: original, close: close)
      end
    end
  end
end
