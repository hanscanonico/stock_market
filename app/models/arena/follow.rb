# frozen_string_literal: true

module Arena
  # Sends its user an email when a ready-made strategy, tested on one asset, buys or sells.
  class Follow < ApplicationRecord
    belongs_to :user

    before_validation :start_from_the_test, on: :create

    validates :example_symbol, :seen_through, presence: true
    validates :example_key, uniqueness: { scope: %i[user_id example_symbol] }
    validates :held, inclusion: { in: [true, false] }
    validate :below_quota, on: :create

    # Those the code still has the strategy and the asset for, oldest first.
    def self.current = order(:created_at, :id).select(&:example)

    # The ones a user gets emails for: a user back on the free plan keeps the rest, paused.
    def self.active_for(user)
      follows = user.arena_follows.current
      follows.first(Entitlement.arena_follow_limit(user) || follows.size)
    end

    def example = @example ||= Example.find(example_key, example_symbol)
    def paused? = self.class.active_for(user).exclude?(self)
    def stance = test&.then { |stored| Stance.after(stored.last_trade) }

    # "Golden cross" sold the Nasdaq-100 (QQQ)
    def news = headline(held ? "bought" : "sold")
    def announcement = headline(held ? "would_sell" : "would_buy")
    def cancellation = headline("called_off")

    # Whether the trade of this close is still to be announced (ADR 0032). A follow that hasn't had the news of the
    # last close, +after+, may hold the other position: it waits for the next email.
    def unannounced?(day, after:) = announced_on != day && seen_through == after

    def announced!(day) = update_columns(announced_on: day, updated_at: Time.current)

    # Nil after the first job to ask on that day.
    def claim_notification!(day)
      with_lock { update_columns(notified_on: day, updated_at: Time.current) if notified_on != day }
    end

    # What the newest run of the test has to tell, once: :moved, :called_off, or nil.
    def claim_news!
      with_lock do
        stored = test if example
        next unless stored

        position = Stance.after(stored.last_trade)
        news = news_of(position, stored.data_through)
        update_columns(held: position.held, seen_through: stored.data_through, updated_at: Time.current)
        news
      end
    end

    private

    # A renewal can also move old trades: a position that changed on a day already seen isn't news.
    def news_of(position, through)
      traded_on = position.since || seen_through
      return (:moved unless traded_on == announced_on) if position.held != held && traded_on > seen_through

      :called_off if announced_on&.between?(seen_through + 1, through) && traded_on < announced_on
    end

    def headline(key)
      I18n.t(key, scope: "arena.follows.news", strategy: example.template.name, asset: example.asset_in_text)
    end

    def test
      Backtest.asset_examples.without_series.with_last_trade.find_by(slice(:example_key, :example_symbol))
    end

    def start_from_the_test
      stored = test or return

      assign_attributes(held: Stance.after(stored.last_trade).held, seen_through: stored.data_through)
    end

    def below_quota
      return if user.nil? || Entitlement.arena_follow_quota_left?(user)

      errors.add(:base, :follow_quota_exceeded, count: Entitlement.arena_follow_limit(user))
    end
  end
end
