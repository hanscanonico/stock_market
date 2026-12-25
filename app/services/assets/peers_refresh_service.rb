# frozen_string_literal: true

module Assets
  # Finds, for each asset, those of its category that moved the most like it over a year.
  class PeersRefreshService
    PERIOD = 1.year
    CLOSE_ENOUGH = 0.5
    MOST = 8

    def self.call = new.call

    # Returns how many assets have at least one.
    def call
      peers = Asset::CATEGORIES.flat_map { |category| closest_in(category) }

      AssetPeer.transaction do
        AssetPeer.delete_all
        AssetPeer.insert_all!(peers) if peers.any?
      end
      peers.pluck(:asset_id).uniq.size
    end

    private

    def closest_in(category)
      moves = moves_in(category)
      found = moves.to_h { |one| [one.asset_id, []] }
      moves.combination(2) do |one, other|
        correlation = one.correlation_with(other)
        next unless correlation && correlation >= CLOSE_ENOUGH

        found[one.asset_id] << row(one, other, correlation)
        found[other.asset_id] << row(other, one, correlation)
      end
      found.values.flat_map { |rows| rows.max_by(MOST) { |row| row[:correlation] } }
    end

    def row(one, other, correlation)
      { asset_id: one.asset_id, peer_id: other.asset_id, correlation: correlation, since: [one.since, other.since].max }
    end

    def moves_in(category)
      assets = Asset.by_type(category).tracked.recently_priced
      closes = assets.ids.index_with { |asset_id| closes_of(asset_id) }.compact_blank
      days = closes.values.flat_map(&:keys).uniq.sort
      closes.map { |asset_id, by_date| DailyMoves.new(asset_id, by_date, days) }
    end

    def closes_of(asset_id)
      Value.where(asset_id: asset_id, date: PERIOD.ago.to_date.., close: 0.0001..)
           .pluck(:date, :close).to_h.transform_values(&:to_f)
    end
  end
end
