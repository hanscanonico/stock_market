# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Watchlist items" do
  let(:user) { create(:user) }
  let!(:frame_ids) { %w[AAPL MSFT].index_with { |symbol| frame_id_on_the_list(create(:stock, symbol: symbol)) } }
  let(:star) { response.parsed_body.at_css("turbo-stream") }

  def frame_id_on_the_list(stock)
    sign_in user
    get instruments_path(search: stock.symbol)
    response.parsed_body.at_css(".asset-table-row turbo-frame")["id"]
  end

  it "gives each star of the list a frame of its own" do
    expect(frame_ids.values.uniq.size).to eq(2)
  end

  it "fills the star of the added asset", :aggregate_failures do
    post watchlist_items_path, params: { symbol: "MSFT" }, as: :turbo_stream

    expect(star["target"]).to eq(frame_ids["MSFT"])
    expect(star.at_css("turbo-frame")["id"]).to eq(frame_ids["MSFT"])
    expect(star.at_css("form:has(.active)")["action"]).to eq(watchlist_item_path(user.watchlist_items.sole))
  end

  it "empties the star of the removed asset", :aggregate_failures do
    item = create(:watchlist_item, user: user, asset: Asset.find_by_symbol("MSFT"))

    delete watchlist_item_path(item), as: :turbo_stream

    expect(star["target"]).to eq(frame_ids["MSFT"])
    expect(star.at_css(".active")).to be_nil
    expect(star.at_css("form")["action"]).to eq(watchlist_items_path)
  end
end
