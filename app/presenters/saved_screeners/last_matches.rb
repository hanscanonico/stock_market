# frozen_string_literal: true

module SavedScreeners
  # The assets that the last run of a saved search found, the first of them named.
  class LastMatches
    MOST = 12

    attr_reader :shown, :hidden_count

    # By saved search, without those whose last run found nothing or came before its assets were kept.
    def self.of(screeners)
      ids = screeners.index_with { |screener| Array(screener.last_matched_asset_ids) }.compact_blank
      assets = Asset.where(id: ids.values.flatten).index_by(&:id)
      ids.transform_values { |found| new(assets.values_at(*found).compact) }
    end

    def initialize(assets)
      @shown = assets.first(MOST)
      @hidden_count = assets.size - @shown.size
    end
  end
end
