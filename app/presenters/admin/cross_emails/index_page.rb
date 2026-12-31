# frozen_string_literal: true

module Admin
  module CrossEmails
    # Counts only: an admin never sees the addresses (ADR 0047).
    class IndexPage
      DAILY_WINDOW = 30.days

      def self.build(...)
        new(...)
      end

      def waiting_total = waiting.values.sum

      def waiting_detail = waiting.map { |symbol, count| "#{symbol}: #{count}" }.join(", ")

      def unconfirmed = @unconfirmed ||= CrossEmail.unconfirmed.count

      def accounts = @accounts ||= User.where(signup_source: CrossEmail::SIGNUP_SOURCE).count

      def daily = @daily ||= CrossEmailTally.since(DAILY_WINDOW.ago.to_date).by_day

      def events = CrossEmailTally::EVENTS

      def daily_window_days = DAILY_WINDOW.in_days.to_i

      private

      def waiting = @waiting ||= CrossEmail.confirmed.joins(:asset).group("assets.symbol").count
    end
  end
end
