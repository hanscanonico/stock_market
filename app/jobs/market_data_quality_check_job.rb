# frozen_string_literal: true

# Checks what the night's syncs stored, where MarketDataFreshnessCheckJob checks that they ran (ADR 0009).
class MarketDataQualityCheckJob < ApplicationJob
  include HealthAlerting

  queue_as :maintenance

  # Over a day, yet short of the day before's 05:30 commodity sync (check at 06:20), or its bars are read twice.
  NEW_BAR_WINDOW = 24.5.hours
  MAX_GAP_DAYS = 31
  MAX_DAILY_MOVE = BigDecimal("0.5")
  MAX_UNTRADED_MOVE = BigDecimal("0.1")
  MAX_EVENT_MOVE = BigDecimal("0.08")
  LARGE_PAYOUT = BigDecimal("0.08")
  UNTRADED_CHECKED_TYPES = %w[Assets::Stock Assets::Etf].freeze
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
    ["moves over #{(MAX_DAILY_MOVE * 100).round}% with no split", :unexplained_move?, :day_and_move],
    ["moves over #{(MAX_UNTRADED_MOVE * 100).round}% on a day with no trades", :untraded_move?, :day_and_move],
    ["moves over #{(MAX_EVENT_MOVE * 100).round}% on a spin-off, merger or payout over " \
     "#{(LARGE_PAYOUT * 100).round}% of the price", :event_move?, :day_and_move],
    ["no trades and no move, as after a buyout", :stopped_trading?, :day],
    ["gaps over #{MAX_GAP_DAYS} days", :gap?, :gap]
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

  # Recent bars written or rewritten with other values, as when the source records a split a day late. Older ones
  # are history a first import or a refresh brought, where Yahoo's own old quirks live.
  def new_bars
    Assets::Value.joins(:asset).joins(PREVIOUS_BAR)
                 .where(updated_at: NEW_BAR_WINDOW.ago.., date: Asset.stale_cutoff..)
                 .order("assets.symbol", :date)
                 .select("assets.symbol", "assets.assetable_type", "asset_values.date", "asset_values.open",
                         "asset_values.high", "asset_values.low", "asset_values.close", "asset_values.volume",
                         "asset_values.stock_splits", "asset_values.dividends",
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

  def unexplained_move?(bar) = moved_over?(bar, MAX_DAILY_MOVE)

  # Currencies and rates never report volume, and thin commodities make such moves for real.
  def untraded_move?(bar)
    untraded?(bar) && moved_over?(bar, MAX_UNTRADED_MOVE) && !unexplained_move?(bar)
  end

  # Yahoo can go on repeating the last close of a company bought out (ADR 0016), so its bars never look stale.
  def stopped_trading?(bar)
    untraded?(bar) && bar.close == bar.previous_close && Asset.symbols_with_fate.exclude?(bar.symbol) &&
      AssetTakeover.closed(bar.symbol, on: bar.date).nil?
  end

  # A spin-off or a merger comes as a split of a ratio like 1.319, a payout with it or alone: the source can count
  # it twice, upside down, or per share on the wrong side of a reverse split.
  def event_move?(bar)
    (uneven_split?(bar) || large_payout?(bar)) && big_move?(bar, MAX_EVENT_MOVE) && !unexplained_move?(bar)
  end

  def uneven_split?(bar)
    [0, 1].exclude?(bar.stock_splits) && Assets::StockSplit.from_ratio(bar.stock_splits).nil?
  end

  # The previous close is already net of the payout, which the source deducts from every earlier bar.
  def large_payout?(bar)
    bar.previous_close.present? && bar.dividends > LARGE_PAYOUT * (bar.previous_close + bar.dividends)
  end

  def untraded?(bar)
    UNTRADED_CHECKED_TYPES.include?(bar.assetable_type) && bar.volume.zero? && bar.high == bar.low
  end

  def moved_over?(bar, limit) = bar.stock_splits.zero? && big_move?(bar, limit)

  # What is left of a bankrupt company trades at a fraction of a cent, where one tick can double the price.
  def big_move?(bar, limit)
    bar.previous_close&.positive? && move(bar).abs > limit && Asset.symbols_with_fate.exclude?(bar.symbol)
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
    Asset.tracked.stale.order(:symbol).pluck(:symbol, :current_price_date)
  end
end
