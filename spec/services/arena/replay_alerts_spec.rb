# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alerts that follow a tested strategy" do
  let(:days) { (Date.new(2024, 1, 2)..Date.new(2026, 6, 30)).select(&:on_weekday?) }
  let!(:asset) do
    create(:stock, symbol: "WAVE").tap do |stock|
      seed_asset_values(stock, days) do |_date, i|
        close = 150 + (30 * Math.sin(i / 20.0)) + (12 * Math.sin(i / 7.0)) + (5 * Math.sin(i / 2.3))
        { open: close, close: close, high: close + 1, low: close - 1 }
      end
    end
  end

  def trades_of(rulebook)
    test = Arena::Backtest.new(strategy_key: "custom_rules", horizon: "continuous", starts_on: Date.new(2025, 1, 2),
                               ends_on: days.last, config: { **rulebook.to_config, "top_n" => 1, "frictionless" => false })
    run = Arena::ReplayService.call(agent: test.agent, starts_on: test.starts_on, ends_on: test.ends_on)
    run.rounds.flat_map(&:trades).group_by { |trade| trade.side.to_sym }.transform_values { |trades| trades.map(&:executed_on) }
  end

  def fires?(condition, day)
    pair = [ScreenerCriteria.new(condition), asset]
    Indicators::ConditionEvaluationService.answers([pair], as_of: day)[pair].state == :holds
  end

  templates = Arena::RuleTemplate.all.select { |template| Arena::Rulebook.build(template.config).alerts.any? }
  templates.each do |template|
    it "fire on every trade of #{template.key}, after a start that may already be in", :aggregate_failures do
      rulebook = Arena::Rulebook.build({ **template.config, "symbols" => ["WAVE"] })
      trades = trades_of(rulebook)
      expect(trades.values.flatten.size).to be > 2

      rulebook.alerts.each do |side, condition|
        followed = trades.fetch(side) - [trades.values.flatten.min]
        expect(followed.reject { |day| fires?(condition, day) }).to be_empty
      end
    end
  end
end
