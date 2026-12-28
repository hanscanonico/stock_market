# frozen_string_literal: true

module ArenaMixes
  # As a saved config has it: mix_config("year", "SPY" => 60, "IEF" => 40).
  def mix_config(rebalance, percents)
    { "mix" => percents.map { |symbol, percent| { "symbol" => symbol, "percent" => percent } }, "rebalance" => rebalance }
  end
end

RSpec.configure { |config| config.include ArenaMixes }
