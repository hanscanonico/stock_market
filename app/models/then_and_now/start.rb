# frozen_string_literal: true

module ThenAndNow
  # Where a line starts: at the first close on or after +on+, or +sessions_before+ the last close on or before +on+,
  # or before the last close of all when +on+ is nil.
  Start = Data.define(:symbol, :on, :sessions_before) do
    def self.on(symbol, date) = new(symbol: symbol, on: date, sessions_before: nil)
    def self.before(symbol, sessions, date = nil) = new(symbol: symbol, on: date, sessions_before: sessions)

    def counted? = !sessions_before.nil?
  end
end
