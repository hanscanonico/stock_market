# frozen_string_literal: true

require "rails_helper"

RSpec.describe WatchlistHelper, type: :helper do
  describe "#watchlist_frame_id" do
    context "with a concrete asset" do
      it "uses the class name as type" do
        stock = build_stubbed(:stock)
        expect(helper.watchlist_frame_id(stock)).to eq("watchlist_toggle_Assets_Stock_#{stock.id}")
      end
    end

    context "with an Assets::All record" do
      it "uses asset_type instead of Assets::All" do
        all_asset = instance_double(Assets::All, asset_type: "Assets::Crypto", id: 42)
        allow(all_asset).to receive(:is_a?).with(Assets::All).and_return(true)
        expect(helper.watchlist_frame_id(all_asset)).to eq("watchlist_toggle_Assets_Crypto_42")
      end
    end
  end
end
