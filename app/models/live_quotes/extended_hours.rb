# frozen_string_literal: true

module LiveQuotes
  # Trading in US stocks and ETFs before the opening and after the close. +price+, +at+ and +session+ (:before or
  # :after) are those of the last trade since the session's own last price, or nil.
  ExtendedHours = Data.define(:opens_at, :closes_at, :price, :at, :session) do
    def initialize(price: nil, at: nil, session: nil, **) = super

    # The day's hours can be known before its first trade, and the last trade stays until then.
    def self.latest(known)
      last = known.max_by { |hours| hours.at.to_i }
      known.max_by(&:closes_at)&.with(price: last.price, at: last.at, session: last.session)
    end

    def trading?(now) = now.between?(opens_at, closes_at)
  end
end
