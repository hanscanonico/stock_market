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

  describe "from the field of the watchlist's page" do
    let(:choice) { { symbol: "MSFT", origin: "watchlist" } }

    it "draws the list again, whose prices follow the new row too", :aggregate_failures do
      post watchlist_items_path, params: choice, as: :turbo_stream

      list, _, added = response.parsed_body.css("turbo-stream").to_a
      expect(list["target"]).to eq("watchlist")
      expect(list.at_css("[data-live-quotes-url-value]")["data-live-quotes-url-value"]).to include("symbols=MSFT")
      expect(added.text.strip).to eq("MSFT is on your watchlist.")
    end

    it "writes the name of an asset as text" do
      create(:stock, symbol: "AIR.PA", custom_name: "<b>Bold</b>")
      post watchlist_items_path, params: choice.merge(symbol: "AIR.PA"), as: :turbo_stream
      expect(response.body).to include("&lt;b&gt;Bold&lt;/b&gt; is on your watchlist.")
    end

    it "goes back to the page without Turbo" do
      post watchlist_items_path, params: choice, headers: { "Referer" => watchlist_url }
      expect(response).to redirect_to(watchlist_url)
    end
  end

  describe "from a page opened before another tab changed the star" do
    let(:microsoft) { Asset.find_by_symbol("MSFT") }
    let(:mine) { WatchlistItem.where(user: user) }

    def star_of_the_list
      get instruments_path(search: "MSFT")
      response.parsed_body.at_css(".asset-table-row turbo-frame form")
    end

    def press(form, **)
      post(form["action"], params: form.css("input").to_h { |input| [input["name"], input["value"]] }, **)
    end

    it "fills the star again, for the item already there", :aggregate_failures do
      empty = star_of_the_list
      item = create(:watchlist_item, user: user, asset: microsoft)
      press(empty, as: :turbo_stream)

      expect(star.at_css("form:has(.active)")["action"]).to eq(watchlist_item_path(item))
      expect(mine.sole).to eq(item)
    end

    it "empties the star again, whether the item is gone or was given anew", :aggregate_failures do
      create(:watchlist_item, user: user, asset: microsoft)
      filled = star_of_the_list
      [-> {}, -> { create(:watchlist_item, user: user, asset: microsoft) }].each do |since|
        mine.destroy_all
        since.call
        press(filled, as: :turbo_stream)

        expect(star.at_css("form:has(.watchlist-toggle:not(.active))")["action"]).to eq(watchlist_items_path)
        expect(mine).to be_empty
      end
    end

    it "goes back to the page without Turbo", :aggregate_failures do
      empty = star_of_the_list
      press(empty)
      filled = star_of_the_list
      press(empty, headers: { "Referer" => watchlist_url })
      expect(response).to redirect_to(watchlist_url)

      2.times { press(filled, headers: { "Referer" => watchlist_url }) }
      expect(response).to redirect_to(watchlist_url)
    end
  end

  it "answers 404 to an asset that isn't one", :aggregate_failures do
    [{ symbol: { x: "AAPL" } }, { symbol: ["AAPL"] }, { symbol: "" }, { symbol: "NOPE" }, {}].each do |params|
      post watchlist_items_path, params: params
      expect(response).to have_http_status(:not_found), params.inspect

      delete watchlist_item_path(0), params: params
      expect(response).to have_http_status(:not_found), params.inspect
    end
  end
end
