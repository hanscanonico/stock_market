# frozen_string_literal: true

module SavedScreeners
  # The assets that the last run of a saved search found, the first of them named.
  class LastMatches
    MOST = 12

    attr_reader :shown, :hidden_count

    # By saved search, without those whose last run found nothing or came before its assets were kept.
    def self.of(screeners)
      ids = screeners.index_with { |screener| Array(screener.last_matched_asset_ids) }.compact_blank
      assets = Asset.where(id: ids.values.flat_map { |found| found.first(MOST) }).index_by(&:id)
      ids.transform_values { |found| new(assets.values_at(*found.first(MOST)).compact, count: found.size) }
    end

    def initialize(shown, count:)
      @shown = shown
      @hidden_count = [count - MOST, 0].max
    end
  end
end
