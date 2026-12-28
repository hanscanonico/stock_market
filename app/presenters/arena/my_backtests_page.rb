# frozen_string_literal: true

module Arena
  # A member's own tests, the newest first: those they saved under a name, then the others a page at a time.
  class MyBacktestsPage
    def self.build(user:, paginate:)
      new(user: user, paginate: paginate)
    end

    def initialize(user:, paginate:)
      @tests = user.arena_backtests.without_series.order(created_at: :desc)
      @pagy, @others = paginate.call(@tests.unsaved)
    end

    attr_reader :pagy, :others

    # At the top of the first page alone.
    def saved = pagy.page == 1 ? every_saved : []
    def any_saved? = every_saved.any?

    private

    def every_saved = @every_saved ||= @tests.saved.to_a
  end
end
