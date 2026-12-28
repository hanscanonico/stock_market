# frozen_string_literal: true

module Arena
  # A page of a member's own tests: those saved under a name come first, then the others, each from the newest.
  class MyBacktestsPage
    def self.build(user:, paginate:)
      new(user: user, paginate: paginate)
    end

    def initialize(user:, paginate:)
      @pagy, backtests = paginate.call(user.arena_backtests.without_series.saved_first)
      @saved, @others = backtests.partition(&:name)
    end

    attr_reader :pagy, :saved, :others

    def starting_points = StartingPoint.all
  end
end
