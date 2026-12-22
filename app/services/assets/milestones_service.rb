# frozen_string_literal: true

module Assets
  # The first close at or above each round level, and the last close below it since.
  class MilestonesService
    include Callable
    include ArticleDataQueries

    Milestone = Data.define(:level, :reached_on, :last_below_on)
    Result = Data.define(:last_date, :last_close, :milestones)

    # +from+ is the lowest level, and +step+ the gap between two of them.
    def initialize(symbol:, from:, step:)
      @symbol = symbol
      @from = from
      @step = step
    end

    def call
      asset = find_assets([@symbol]).first
      cached("milestones", [asset], @symbol, @from, @step) { compute(asset) } if asset
    end

    private

    def compute(asset)
      @bars = closes_since_last_hole(asset)
      return if @bars.empty?

      last_date, last_close = @bars.last
      highest = @bars.map(&:last).max.floor
      milestones = (@from..highest).step(@step).filter_map { |level| milestone(level) }
      Result.new(last_date: last_date, last_close: last_close, milestones: milestones) if milestones.any?
    end

    # Nil when the first close we have is already above the level: it may have been reached before.
    def milestone(level)
      reached = @bars.index { |_, close| close >= level }
      return if reached.zero?

      below = @bars.rindex { |_, close| close < level }
      Milestone.new(level: level, reached_on: @bars[reached].first,
                    last_below_on: (@bars[below].first if below > reached))
    end
  end
end
