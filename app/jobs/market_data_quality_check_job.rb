# frozen_string_literal: true

# Checks what the night's syncs stored, where MarketDataFreshnessCheckJob checks that they ran (ADR 0009).
class MarketDataQualityCheckJob < ApplicationJob
  include HealthAlerting

  queue_as :maintenance

  NEW_BAR_WINDOW = 25.hours
  # Bars older than this are history a first import or a refresh brought; Yahoo's own old quirks live there.
  RECENT_DAYS = 10
  MAX_GAP_DAYS = 31
  MAX_DAILY_MOVE = 0.5
  RANGE_TOLERANCE = 0.0001
  LISTED_PER_PROBLEM = 10
  PREVIOUS_BAR = <<~SQL.squish
    LEFT JOIN LATERAL (SELECT p.date, p.close FROM asset_values p
                       WHERE p.asset_id = asset_values.asset_id AND p.date < asset_values.date
                       ORDER BY p.date DESC LIMIT 1) previous ON TRUE
  SQL

  BAR_PROBLEMS = [
    ["zero prices", :zero_price?, :day],
    ["closes outside the day's range", :outside_range?, :day],
    ["moves over 50% with no split", :unexplained_move?, :day_and_move],
    ["gaps over 31 days", :gap?, :gap]
  ].freeze

  def perform
    bars = new_bars.to_a
    problems = BAR_PROBLEMS.map do |label, check, describe|
      problem(label, bars.select { |bar| send(check, bar) }) { |bar| send(describe, bar) }
    end
    problems << problem("stale symbols", stale_symbols) { |symbol, date| "#{symbol} since #{date}" }
    alert(problems.compact.join("; ")) if problems.any?
  end

  private

  def new_bars
    Assets::Value.joins(:asset).joins(PREVIOUS_BAR)
                 .where(created_at: NEW_BAR_WINDOW.ago.., date: (Date.current - RECENT_DAYS)..)
                 .order("assets.symbol", :date)
                 .select("assets.symbol", "asset_values.date", "asset_values.open", "asset_values.high",
                         "asset_values.low", "asset_values.close", "asset_values.stock_splits",
                         "previous.date AS previous_date", "previous.close AS previous_close")
  end

  def problem(label, items, &)
    return if items.empty?

    listed = items.first(LISTED_PER_PROBLEM).map(&)
    listed << "#{items.size - LISTED_PER_PROBLEM} more" if items.size > LISTED_PER_PROBLEM
    "#{label}: #{listed.join(', ')}"
  end

  def zero_price?(bar)
    [bar.open, bar.high, bar.low, bar.close].any?(&:zero?)
  end

  def outside_range?(bar)
    bar.close > bar.high * (1 + RANGE_TOLERANCE) || bar.close < bar.low * (1 - RANGE_TOLERANCE)
  end

  def unexplained_move?(bar)
    bar.previous_close.to_f.positive? && bar.stock_splits.zero? && move(bar).abs > MAX_DAILY_MOVE
  end

  def move(bar)
    (bar.close / bar.previous_close) - 1
  end

  def gap?(bar)
    bar.previous_date.present? && (bar.date - bar.previous_date) > MAX_GAP_DAYS
  end

  def day(bar) = "#{bar.symbol} #{bar.date}"

  def day_and_move(bar) = "#{day(bar)} (#{format('%+.1f%%', move(bar) * 100)})"

  def gap(bar) = "#{bar.symbol} #{bar.previous_date} to #{bar.date}"

  def stale_symbols
    cutoff = Date.current - RECENT_DAYS
    Asset.where(symbol: Asset.all_symbols_by_category.values.flatten).newest_bar_dates_by_symbol
         .select { |_symbol, date| date && date < cutoff }.sort
  end
end
