# frozen_string_literal: true

module Arena
  # A user who wants an email when a ready-made strategy, tested on one asset, buys or sells.
  class Follow < ApplicationRecord
    belongs_to :user

    # The position its user knows about: what the test's page said, then what the last email told.
    before_validation(on: :create) { self.held = stance&.held }

    validates :example_symbol, presence: true
    validates :example_key, uniqueness: { scope: %i[user_id example_symbol] }
    validates :held, inclusion: { in: [true, false] }
    validate :below_quota, on: :create

    def self.current = order(:created_at).select(&:example)

    # Nil once the code no longer has the strategy or the asset.
    def example = Example.find(example_key, example_symbol)

    def stance
      stored = Backtest.asset_examples.without_series.with_last_trade.find_by(slice(:example_key, :example_symbol))
      Stance.after(stored.last_trade) if stored
    end

    # "Golden cross" sold the Nasdaq-100 (QQQ)
    def news
      I18n.t(held ? "bought" : "sold", scope: "arena.follows.news", strategy: example.template.name,
                                       asset: example.asset_in_text)
    end

    # Under the row's lock, so two runs can't both tell the same trade; false when there is nothing new.
    def claim_move!
      with_lock do
        position = stance
        next false if example.nil? || position.nil? || position.held == held

        update_columns(held: position.held, updated_at: Time.current)
      end
    end

    private

    def below_quota
      return if user.nil? || Entitlement.arena_follow_quota_left?(user)

      errors.add(:base, :follow_quota_exceeded, count: Entitlement.arena_follow_limit(user))
    end
  end
end
