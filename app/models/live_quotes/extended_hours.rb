# frozen_string_literal: true

module LiveQuotes
  # Trading before the opening and after the close, in US stocks and ETFs or (+session+ :futures) in an index's
  # futures. +price+, +at+ and +session+ are those of the last trade, or nil. +base+: the futures' price at the close.
  ExtendedHours = Data.define(:opens_at, :closes_at, :price, :at, :session, :base) do
    def initialize(price: nil, at: nil, session: nil, base: nil, **) = super

    # The day's hours can be known before its first trade, and the last trade stays until then. A price seen again is
    # that of the same trade: a list's answer has no time, and gives it the one it was asked at.
    def self.latest(known)
      last = known.max_by { |hours| hours.at.to_i }
      since = known.select { |hours| hours.same_trade?(last) }.filter_map(&:at).min
      known.max_by(&:closes_at)&.with(price: last.price, at: since, session: last.session, base: last.base)
    end

    def same_trade?(other) = session == other.session && (price.to_f - other.price.to_f).abs < 0.001

    def trading?(now) = now.between?(opens_at, closes_at)
    def futures? = session == :futures
  end
end
