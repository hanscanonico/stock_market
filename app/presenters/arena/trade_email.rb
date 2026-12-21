# frozen_string_literal: true

module Arena
  # What a user's agents just traded, and where each one stands against the S&P 500.
  class TradeEmail
    SYMBOLS_IN_SUBJECT = 3
    Section = Data.define(:page, :buys, :sells) do
      delegate :agent, :current_value, :current_return, :benchmark_return, :edge, to: :page
    end

    def self.build(trade_ids:)
      new(trades: Trade.where(id: trade_ids).includes(:asset, round: :agent).order(:id).to_a)
    end

    def initialize(trades:)
      @trades = trades
    end

    def agents
      @agents ||= @trades.group_by { |trade| trade.round.agent }.map do |agent, trades|
        buys, sells = trades.partition(&:side_buy?)
        Section.new(page: AgentPage.new(agent: agent), buys: buys, sells: sells)
      end
    end

    def subject
      return I18n.t("arena.trade_mailer.new_trades.subject.several", count: agents.size) if agents.many?

      section = agents.first
      sides = [side_summary("bought", section.buys), side_summary("sold", section.sells)].compact
      I18n.t("arena.trade_mailer.new_trades.subject.one_agent", agent: section.agent.name, trades: sides.to_sentence)
    end

    private

    def side_summary(verb, trades)
      return if trades.empty?

      symbols = trades.map { |trade| trade.asset.symbol }.uniq
      listed = symbols.to_sentence if symbols.size <= SYMBOLS_IN_SUBJECT
      I18n.t("arena.trade_mailer.new_trades.#{verb}",
             assets: listed || I18n.t("arena.trade_mailer.new_trades.assets", count: symbols.size))
    end
  end
end
