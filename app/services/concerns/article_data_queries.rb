# frozen_string_literal: true

# Daily-close reads shared by the Articles:: data services that feed the live tables inside articles.
module ArticleDataQueries
  include CachedRead

  Series = Data.define(:symbol, :name, :currency) do
    # The results are cached once for every language, so the name is translated on the way out.
    def name = Asset.translated_name(symbol) || to_h[:name]
  end

  # Real closures (1933 bank holiday, 9/11) last under two weeks; longer silences are holes in the imported history.
  DATA_GAP_DAYS = 31
  # How far a found bar may sit before the date asked for, so a hole is never read as a start price.
  START_TOLERANCE_DAYS = 10

  private

  def find_assets(symbols)
    Asset.where(symbol: symbols).index_by(&:symbol).values_at(*symbols).compact
  end

  # Blank when any asset has never synced, which CachedRead treats as "do not cache".
  def combined_fingerprint(assets)
    prints = assets.map(&:cache_fingerprint)
    prints.join("+") if prints.all?(&:present?)
  end

  def cached(namespace, assets, *discriminators, &)
    cache_read("articles/#{namespace}", combined_fingerprint(assets), *discriminators,
               assets.map { |asset| OfficialYearEnds.closes(asset.symbol) }, &)
  end

  def series_for(asset)
    Series.new(symbol: asset.symbol, name: asset.name, currency: asset.currency)
  end

  def latest_close(asset)
    close_on_or_before(asset, Date.current)
  end

  def close_on_or_before(asset, date)
    date, close = asset.asset_values.on_or_before(date).order(date: :desc).pick(:date, :close)
    [date, close.to_f] if date
  end

  # The source lacks the last session of some years, which OfficialYearEnds has.
  def closes_between(asset, from, to)
    closes = asset.asset_values.where(date: from..to).order(:date).pluck(:date, :close)
                  .map { |date, close| [date, close.to_f] }
    return closes if closes.empty? || OfficialYearEnds.closes(asset.symbol).empty?

    OfficialYearEnds.complete(asset.symbol, closes.to_h, closes.first.first..closes.last.first).sort
  end

  # A change measured across missing sessions would pass for a single move.
  def closes_since_last_hole(asset, from: nil)
    contiguous_segments(closes_between(asset, from, Date.current)).last || []
  end

  def contiguous_segments(closes)
    closes.slice_when { |(before, _), (after, _)| after - before > DATA_GAP_DAYS }.to_a
  end

  # The first month is left out when the history starts after its first days.
  def month_starts(bars)
    starts = bars.uniq { |date, _| date.beginning_of_month }
    starts.first && starts.first.first.day > START_TOLERANCE_DAYS ? starts.drop(1) : starts
  end

  def close_near(asset, date)
    found_date, close = close_on_or_before(asset, date)
    [found_date, close] if found_date && date - found_date <= START_TOLERANCE_DAYS
  end

  # Rounded far below what a close can show, so that an exact 1% isn't lost to binary fractions.
  def change_percent(before, after) = (((after / before) - 1) * 100).round(9)

  # One change per horizon, in sessions after +session+. Nil where the closes don't reach that far.
  def changes_after(bars, session, horizons)
    horizons.map do |sessions|
      _, later = bars[session + sessions]
      change_percent(bars[session].last, later) if later
    end
  end

  # From every close that is followed by that many sessions.
  def changes_over(closes, sessions)
    closes.zip(closes.drop(sessions)).filter_map { |from, to| change_percent(from, to) if to }
  end

  def annualized_percent(growth, from, to)
    years = (to - from) / 365.25
    return if years <= 0 || growth <= 0

    ((growth**(1 / years)) - 1) * 100
  end
end
