# frozen_string_literal: true

module Contests
  # Every line bought in equal parts at the first day's close and held, from the stored closes, which take in dividends
  # and are corrected after a split. Nothing is stored: each reading works it out again (ADR 0069).
  class ResultsService
    include Callable
    include CachedRead

    # A share halted on the first day starts from its last close before it.
    MAX_AGE = 7
    # Further behind than this, a share has stopped trading, as in Assets::GroupSession.
    STOPPED_AFTER = Assets::GroupSession::MAX_LAG

    # +counted_on+: the close it is counted at, when before the contest's newest one; +paid+ once bought for cash.
    Holding = Data.define(:asset_id, :change, :counted_on, :paid)

    # +points+ follow +days+, the change in % at each close; empty while a holding has no close to start from.
    Line = Data.define(:key, :holdings, :points) do
      def change
        return if holdings.empty? || holdings.any? { it.change.nil? }

        holdings.sum(&:change) / holdings.size
      end
    end

    Results = Data.define(:as_of, :days, :lines) do
      def line(key) = lines.find { it.key == key }
    end

    # +lines+: { key => asset ids }. +index_id+: the asset whose closes set the contest's days.
    def initialize(starts_on:, last_day:, lines:, index_id:)
      @starts_on = starts_on
      @last_day = last_day
      @lines = lines
      @index_id = index_id
    end

    def call
      cache_read("contest_results", fingerprint, @starts_on, @last_day, @lines.sort) { results }
    end

    private

    def results
      return Results.new(as_of: nil, days: [], lines: []) if days.empty?

      Results.new(as_of: days.last, days: days, lines: @lines.map { |key, ids| line(key, ids) })
    end

    def fingerprint = shared_fingerprint(assets.values)

    def line(key, ids)
      holdings = ids.map { holding(it) }
      Line.new(key: key, holdings: holdings, points: holdings.any? && holdings.all?(&:change) ? points(ids) : [])
    end

    def points(ids) = days.each_index.map { |i| ids.sum { |id| changes[id][i] } / ids.size }

    def holding(id)
      paid = takeover(id)&.closed_by?(days.last) || false
      Holding.new(asset_id: id, change: changes[id]&.last, counted_on: (stopped_on(id) unless paid), paid: paid)
    end

    def stopped_on(id)
      last = closes[id]&.last&.first
      last if last && last < days.last
    end

    # The index's sessions from the first day to the last, as far as its closes go.
    def days
      @days ||= (closes[@index_id] || []).map(&:first).grep(@starts_on..@last_day)
    end

    # { asset id => [change in % at each day] }, for those with a close to start from.
    def changes
      @changes ||= closes.filter_map do |id, rows|
        start = rows.rfind { |day, _| day <= @starts_on }&.last
        [id, values(id, rows).map { ((it / start) - 1) * 100 }] if start
      end.to_h
    end

    # At each day, the last close up to it. A company bought for cash is worth the deal's price from its closing day.
    def values(id, rows)
      deal = takeover(id)
      index = 0
      days.map do |day|
        next deal.cash_per_share.to_f if deal&.closed_by?(day)

        index += 1 while index + 1 < rows.size && rows[index + 1].first <= day
        rows[index].last
      end
    end

    def takeover(id) = AssetTakeover::REGISTRY[assets[id]&.symbol]

    # { asset id => [[date, close]] }, oldest first.
    def closes
      @closes ||= Assets::Value.where(asset_id: assets.keys, date: (@starts_on - MAX_AGE)..@last_day).order(:date)
                               .pluck(:asset_id, :date, :close)
                               .group_by(&:first).transform_values do |rows|
        rows.map do |_, day, close|
          [day, close.to_f]
        end
      end
    end

    def assets
      @assets ||= Asset.where(id: [@index_id, *@lines.values.flatten].uniq).select(:id, :symbol,
                                                                                   :last_synced_at).index_by(&:id)
    end
  end
end
