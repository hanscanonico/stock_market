# frozen_string_literal: true

module Arena
  # What the Claude agents bought and sold on their last day of trades, with the reasons they gave that day.
  class ClaudeEmail
    NAMED_IN_SUBJECT = 3
    Purchase = Data.define(:asset, :agents, :reason)

    # Nil when no Claude agent changed what it holds.
    def self.build
      email = new
      email if email.purchases.any? || email.sales.any?
    end

    delegate :traded_on, :record, to: :@page

    def initialize
      @page = StockPicksPage.new
    end

    def purchases
      @purchases ||= @page.bought.map do |asset, agents|
        Purchase.new(asset: asset, agents: agents.size, reason: @page.reason_that_day(asset, agents))
      end
    end

    def reasons? = purchases.any?(&:reason)

    # { asset => the agents that sold it }
    def sales = @page.sold

    def subject
      return subject_for("bought", purchases.map(&:asset)) if purchases.any?

      subject_for("sold", sales.keys)
    end

    private

    def subject_for(verb, assets)
      I18n.t("arena.claude_mailer.moves.#{verb}", assets: listed(assets.map(&:symbol)))
    end

    # "NET, GM, VST and 5 more"
    def listed(symbols)
      rest = symbols.size - NAMED_IN_SUBJECT
      return symbols.to_sentence unless rest.positive?

      named = symbols.first(NAMED_IN_SUBJECT).join(", ")
      I18n.t("arena.claude_mailer.moves.more", count: rest, assets: named)
    end
  end
end
