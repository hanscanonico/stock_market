# frozen_string_literal: true

# Its token stops this kind of email without signing in, and opens nothing else (ADR 0027).
RecurringEmail = Data.define(:kind, :user) do
  def self.find(kind, token)
    user = User.find_signed(token, purpose: purpose(kind)) if self::KINDS.include?(kind)
    new(kind: kind, user: user) if user
  end

  def self.purpose(kind) = "stop_#{kind}"

  def token = user.signed_id(purpose: self.class.purpose(kind))
end

RecurringEmail::KINDS = %w[
  indicator_alerts saved_screeners arena_follows arena_trades claude_trades watchlist_moves welcome
].freeze
