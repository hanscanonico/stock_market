# frozen_string_literal: true

module ShortlistDecisions
  def offered(symbol, *analysts, held: false)
    { "symbol" => symbol, "flagged_by" => analysts,
      "holding" => held ? { "entry_price" => 1.0, "entry_date" => "2026-11-02", "unrealized_return" => 0.0 } : nil }
  end

  # A decision that saw +candidates+ and ranked +picks+, by symbol, with its offers recorded as Arena::DailyJob does.
  def decide(agent, on:, candidates:, picks:, model: "claude-opus-5-5", top_n: 5)
    candidates.each { |candidate| Asset.find_by(symbol: candidate["symbol"]) || create(:stock, symbol: candidate["symbol"]) }
    create(:arena_decision, agent: agent, as_of: on, model: model, picks: picks.map { |symbol| { "symbol" => symbol } },
                            input_payload: { "portfolio" => { "top_n" => top_n }, "candidates" => candidates })
      .tap { Arena::OfferRecordingService.call }
  end
end

RSpec.configure do |config|
  config.include ShortlistDecisions
end
