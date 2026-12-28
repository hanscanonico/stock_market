# frozen_string_literal: true

module Arena
  # A member's saved tests side by side: those they ticked, or else the newest.
  class ComparedBacktestsPage
    MOST_OFFERED = 50

    def self.build(user:, tokens:)
      new(user: user, tokens: tokens)
    end

    def initialize(user:, tokens:)
      @saved = user.arena_backtests.status_succeeded.saved.without_series.order(created_at: :desc)
      @tokens = tokens
    end

    def choices = @choices ||= @saved.limit(MOST_OFFERED).to_a
    def chosen?(test) = chosen.include?(test)

    # Nil unless two or more share some days: +missing+ says what to do then.
    def side_by_side = (together if together&.shared?)

    def missing
      return :shared_day if together

      choices.many? ? :tick : :save
    end

    private

    def together
      @together ||= (SideBySide.new(@saved.select(:equity, :benchmark).where(id: chosen).to_a) if chosen.many?)
    end

    def chosen
      @chosen ||= choices.select { |test| @tokens.nil? || @tokens.include?(test.token) }.first(SideBySide::MOST)
    end
  end
end
