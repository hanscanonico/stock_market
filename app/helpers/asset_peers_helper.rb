# frozen_string_literal: true

module AssetPeersHelper
  # A ticker or a company needs no article, unlike "the S&P 500" or "gold".
  def peers_title(asset)
    return t("asset_peers.title_without_ticker") unless asset.traded_by_ticker?

    t("asset_peers.title", name: asset.common_name)
  end

  def peers_note(asset, peers)
    lowest, highest = peers.map(&:correlation).minmax.map { |correlation| article_number(correlation) }
    range = lowest == highest ? lowest : t("asset_peers.range", lowest: lowest, highest: highest)
    name = asset.traded_by_ticker? ? asset.common_name : t("asset_peers.this_one")
    t("asset_peers.note", name: name, count: peers.size, correlation: range,
                          period: t("asset_peers.period.#{peers.all?(&:over_a_year?) ? 'year' : 'less'}"))
  end
end
