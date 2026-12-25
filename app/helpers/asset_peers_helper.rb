# frozen_string_literal: true

module AssetPeersHelper
  def peer_name(asset) = asset.traded_by_ticker? ? asset.symbol : asset.processed_name

  def peers_note(asset, peers)
    lowest, highest = peers.map(&:correlation).minmax.map { |correlation| article_number(correlation) }
    range = lowest == highest ? lowest : t("asset_peers.range", lowest: lowest, highest: highest)
    t("asset_peers.note", name: peer_name(asset), count: peers.size, correlation: range,
                          period: t("asset_peers.period.#{peers.all?(&:over_a_year?) ? 'year' : 'less'}"))
  end
end
