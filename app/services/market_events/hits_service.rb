# frozen_string_literal: true

module MarketEvents
  # Whether the event happened at each close, before the rule of one case per episode. +first+ is the first close at
  # which it could, nil if none can.
  class HitsService
    include Callable
    include ArticleDataQueries

    RSI_LEVELS = { fall: Articles::RsiSignalsService::OVERSOLD, rise: Articles::RsiSignalsService::OVERBOUGHT }.freeze

    Found = Data.define(:first, :hits)

    # +closes+ are the oldest first.
    def initialize(event:, closes:, horizons:)
      @event = event
      @closes = closes
      @horizons = horizons
    end

    def call
      first, hits = send(@event.kind)
      Found.new(first: first && first < @closes.size ? first : nil, hits: hits)
    end

    private

    def up? = @event.up

    def day = moves(1)
    def week = moves(@horizons.week)

    def moves(sessions)
      [sessions, hits_from(sessions) { |last| beyond?(change_percent(@closes[last - sessions], @closes[last])) }]
    end

    def beyond?(change) = up? ? change >= @event.size : change <= -@event.size

    def streak
      run = 0
      hits = @closes.each_cons(2).map do |before, after|
        moved = up? ? after > before : after < before
        run = moved ? run + 1 : 0
        run >= @event.size
      end
      [@event.size, [false, *hits]]
    end

    def rsi
      values = Articles::RsiSignalsService.values(@closes)
      level = RSI_LEVELS[@event.direction]
      [values.index(&:itself), [false, *crossings(values, level)]]
    end

    # Strictly beyond every other close of the year that ends with it.
    def year
      others = @horizons.year - 1
      [others, hits_from(others) do |session|
        window = @closes[session - others, others]
        up? ? @closes[session] > window.max : @closes[session] < window.min
      end]
    end

    def average
      averages = AverageGaps.averages(@closes, AverageGaps::SLOW)
      gaps = @closes.drop(AverageGaps::SLOW - 1).zip(averages).map { |close, average| close - average }
      [AverageGaps::SLOW - 1, [*Array.new(AverageGaps::SLOW, false), *crossings(gaps, 0)]]
    end

    def cross
      crosses = AverageGaps.crosses(AverageGaps.of(@closes))
      sessions = crosses.filter_map { |session, golden| session if golden == up? }.to_set
      [AverageGaps::SLOW - 1, Array.new(@closes.size) { |session| sessions.include?(session) }]
    end

    # Each value after the first, from one that exists: whether it crossed +level+.
    def crossings(values, level)
      comparator = Indicators::Comparator.fetch(up? ? "crosses_above" : "crosses_below")
      values.each_cons(2).map do |before, after|
        next false unless before && after

        comparator.met?(prev_left: before, curr_left: after, prev_right: level, curr_right: level)
      end
    end

    def hits_from(first)
      Array.new(@closes.size) { |session| session >= first && yield(session) }
    end
  end
end
