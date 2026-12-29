# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Another member's records" do
  let(:user) { create(:user, :pro) }
  let(:theirs) { create(:indicator_alert, asset: create(:stock, symbol: "THEIRS")) }

  before { sign_in user }

  it "answers 404 to pausing their alert, which stays active", :aggregate_failures do
    patch toggle_indicator_alert_path(theirs)

    expect(response).to have_http_status(:not_found)
    expect(theirs.reload).to be_active
  end

  it "answers 404 to deleting their alert, which stays", :aggregate_failures do
    delete indicator_alert_path(theirs)

    expect(response).to have_http_status(:not_found)
    expect(IndicatorAlert.exists?(theirs.id)).to be(true)
  end

  it "answers 404 to removing their star, which stays", :aggregate_failures do
    star = create(:watchlist_item)
    delete watchlist_item_path(star)

    expect(response).to have_http_status(:not_found)
    delete watchlist_item_path(star), params: { symbol: star.asset.symbol }
    expect(WatchlistItem.exists?(star.id)).to be(true)
  end

  it "leaves their star on an asset whose own star is removed", :aggregate_failures do
    star = create(:watchlist_item)
    mine = create(:watchlist_item, user: user, asset: star.asset)
    delete watchlist_item_path(mine)

    expect(WatchlistItem.exists?(mine.id)).to be(false)
    expect(WatchlistItem.exists?(star.id)).to be(true)
  end

  it "leaves their alerts out of the list", :aggregate_failures do
    theirs
    create(:indicator_alert, user: user, asset: create(:stock, symbol: "MINE"))
    get indicator_alerts_path

    expect(response.parsed_body.css(".alert-asset .font-semibold").map(&:text)).to eq(["MINE"])
  end

  it "says that the last alert of one's own is gone, whatever they have" do
    theirs
    delete indicator_alert_path(create(:indicator_alert, user: user)), as: :turbo_stream

    expect(response.body).to include(I18n.t("alerts.index.empty"))
  end

  it "says that the last saved search of one's own is gone, whatever they have" do
    create(:saved_screener)
    delete saved_screener_path(create(:saved_screener, user: user)), as: :turbo_stream

    expect(response.body).to include(ERB::Util.html_escape(I18n.t("saved_screeners.index.empty")))
  end
end
