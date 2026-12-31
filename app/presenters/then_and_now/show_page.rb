# frozen_string_literal: true

module ThenAndNow
  # One of the ready pairs, at its own address.
  class ShowPage
    attr_reader :ready

    def self.build(slug:)
      ready = ReadyPair.find(slug)
      raise ActiveRecord::RecordNotFound unless ready

      new(ready: ready)
    end

    def initialize(ready:)
      @ready = ready
    end

    def others = ReadyPair::ALL - [ready]
    def prepare = pair

    # Nil until both assets have closes enough.
    def pair
      return @pair if defined?(@pair)

      @pair = build_pair if priced? && !lineup.refused?
    end

    private

    def assets = @assets ||= Asset.where(symbol: ready.symbols).index_by(&:symbol)
    def priced? = ready.symbols.all? { assets.key?(it) }

    def lineup
      @lineup ||= LineupService.call(newer: ready.newer, older: ready.older, assets: assets.values,
                                     cache_as: ready.slug)
    end

    def build_pair
      Pair.new(lineup: lineup, newer_asset: assets[ready.newer.symbol], older_asset: assets[ready.older.symbol],
               ready: ready)
    end
  end
end
