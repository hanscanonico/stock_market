# frozen_string_literal: true

module BearMarketsHelper
  def bear_market_headline_text(index)
    t("bear_markets.headline", name: index.name, rises: index.headline.rises, count: index.headline.total,
                               usual: article_percent(index.headline.usual_rise_share, signed: false, precision: 0))
  end
end
