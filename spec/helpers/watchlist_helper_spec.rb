# frozen_string_literal: true

require "rails_helper"

RSpec.describe WatchlistHelper, type: :helper do
  describe "#watchlist_frame_id" do
    context "with an Asset record" do
      it "uses the Asset id" do
        asset = instance_double(Asset, id: 42)
        allow(asset).to receive(:is_a?).with(Asset).and_return(true)
        expect(helper.watchlist_frame_id(asset)).to eq("watchlist_toggle_42")
      end
    end

    context "with an assetable (subclass) record" do
      it "uses the associated Asset id" do
        asset = instance_double(Asset, id: 99)
        stock = instance_double(Assets::Stock, asset: asset)
        allow(stock).to receive(:is_a?).with(Asset).and_return(false)
        expect(helper.watchlist_frame_id(stock)).to eq("watchlist_toggle_99")
      end
    end
  end
end
