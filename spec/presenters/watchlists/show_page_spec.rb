# frozen_string_literal: true

require "rails_helper"

RSpec.describe Watchlists::ShowPage do
  let(:user) { create(:user) }

  def rows = described_class.build(user: user).rows.map { |live, item_id| [live.asset.symbol, item_id] }

  it "offers what many people follow until something is on the list, in the reader's own market first", :aggregate_failures do
    ["AAPL", "^GSPC", "MC.PA", "XYZ"].each { |symbol| create(:stock, symbol: symbol) }
    expect(rows).to eq([["^GSPC", nil], ["AAPL", nil]])
    expect(I18n.with_locale(:fr) { rows }).to eq([["^GSPC", nil], ["MC.PA", nil], ["AAPL", nil]])

    item = create(:watchlist_item, user: user, asset: Asset.find_by_symbol("XYZ"))
    create(:watchlist_item, asset: Asset.find_by_symbol("AAPL"))
    expect(rows).to eq([["XYZ", item.id]])
  end

  it "offers only instruments that we still follow, in each language", :aggregate_failures do
    followed = Asset.all_defined_symbols.pluck(:symbol) - Asset.symbols_with_fate

    expect(described_class::IDEAS.keys).to match_array(I18n.available_locales)
    expect(described_class::IDEAS.values.flatten - followed).to eq([])
  end
end
