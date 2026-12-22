# frozen_string_literal: true

require "rails_helper"

RSpec.describe Quarters::IndexPage do
  subject(:page) { described_class.build(locale: :en) }

  def seed(symbol, first_year)
    dates = (Date.new(first_year - 1, 12, 1)..Date.new(first_year + 1, 12, 31)).select(&:on_weekday?)
    seed_asset_values(create(:index, symbol: symbol), dates) { |_date, i| { close: 100 + i } }
  end

  def years = page.indexes.to_h { |index| [index.name, index.years.map(&:number)] }

  it "starts the S&P 500 in 1950 and the CAC 40 in 1990, whatever older prices we hold" do
    seed("^GSPC", 1949)
    seed("^FCHI", 1989)

    expect(years).to eq("S&P 500" => [1950], "CAC 40" => [1990])
  end

  it "leaves out an index whose prices all come before its first year" do
    seed("^GSPC", 1940)

    expect(page.indexes).to be_empty
  end
end
