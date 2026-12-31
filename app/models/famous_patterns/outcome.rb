# frozen_string_literal: true

module FamousPatterns
  # A pattern until the end of the year it was published, and since.
  Outcome = Data.define(:pattern, :before, :since) do
    delegate :key, :year, :yearly, to: :pattern

    # In whole percent of the extra before, on the pattern's side. Nil when there was none before.
    def share_left
      before_extra = directed(before.extra)
      (directed(since.extra) * 100 / before_extra).round if before_extra.positive?
    end

    def verdict
      share = share_left
      return unless share

      if share < GONE_BELOW then :gone
      elsif share <= WEAKER_UP_TO then :weaker
      else :still_there
      end
    end

    # The limit the share is close enough to that it may cross with the coming closes.
    def near_limit = [GONE_BELOW, WEAKER_UP_TO].find { |limit| share_left && (share_left - limit).abs <= NEAR_LIMIT }

    def beats_chance?
      margin = since.margin
      !margin.nil? && directed(since.extra) > CHANCE_MARGINS * margin
    end

    private

    def directed(extra) = extra * pattern.direction
  end
end
