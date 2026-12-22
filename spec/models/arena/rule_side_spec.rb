# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::RuleSide do
  def rule(text)
    left, comparator, right = text.split(/ (above|below) /)
    fields = { "comparator" => "is_#{comparator}" }.merge(series(left, "indicator_kind", "period", "output"))
    number = Float(right, exception: false)
    Arena::Rule.build(fields.merge(number ? { "threshold" => number } : series(right, "compare_kind", "compare_period", "compare_output")))
  end

  def series(text, *keys) = keys.zip(text.split(":")).to_h.compact

  def excluded?(entry, exit) = rule(entry).excludes?(rule(exit))

  it "tells the rules that can never hold together", :aggregate_failures do
    expect(excluded?("rsi:14:value below 30", "rsi:14:value above 70")).to be(true)
    expect(excluded?("rsi:14:value above 50", "rsi:14:value below 50")).to be(true)
    expect(excluded?("price above sma:200:value", "price below sma:200:value")).to be(true)
    expect(excluded?("macd:26:macd above macd:26:signal", "macd:26:macd below macd:26:signal")).to be(true)
    expect(excluded?("price above bollinger_bands:20:upper", "price below bollinger_bands:20:middle")).to be(true)
  end

  it "tells the rules that sometimes do", :aggregate_failures do
    expect(excluded?("rsi:14:value below 70", "rsi:14:value above 30")).to be(false)
    expect(excluded?("rsi:14:value below 30", "rsi:14:value below 20")).to be(false)
    expect(excluded?("rsi:14:value below 30", "rsi:21:value above 70")).to be(false)
    expect(excluded?("price above sma:200:value", "rsi:14:value above 70")).to be(false)
    expect(excluded?("price above sma:200:value", "price below sma:50:value")).to be(false)
    expect(excluded?("price above bollinger_bands:20:lower", "price below bollinger_bands:20:middle")).to be(false)
    expect(excluded?("price above bollinger_bands:20:upper", "price below bollinger_bands:50:middle")).to be(false)
  end
end
