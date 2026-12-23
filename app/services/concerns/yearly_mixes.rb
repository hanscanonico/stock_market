# frozen_string_literal: true

# Two funds held in given shares over full calendar years, for the live tables inside articles.
module YearlyMixes
  include ArticleDataQueries
  include FinishedMonths

  MIN_YEARS = 5

  Mix = Data.define(:yearly_return, :worst_fall)

  private

  # Every start that leaves at least MIN_YEARS full years, with the days of each year held.
  def years_held_by_start(assets)
    years = full_years(shared_days(assets))
    years.keys[..-MIN_YEARS].index_with { |start| years.select { |year, _| year >= start } }
  end

  def shared_days(assets)
    first, second = assets.map { |asset| closes_since_last_hole(asset).to_h }
    days = first.filter_map { |date, close| [date, [close, second[date]]] if second.key?(date) }
    contiguous_segments(days).last || []
  end

  # Each year's days, from the last close of the year before. Only the last run of years without a gap.
  def full_years(days)
    ends = month_ends(days).keys.select { |month| month.month == 12 }.map(&:year)
    run = ends.slice_when { |year, following| following > year + 1 }.to_a.last || []
    by_year = days.group_by { |date, _| date.year }
    run.each_cons(2).to_h { |before, year| [year, [by_year[before].last, *by_year[year]]] }
  end

  # Put back to its shares at each year's last close.
  def rebalanced(years, share)
    value = 1.0
    values = years.values.flat_map do |days|
      growth(days, share).map { |change| value * change }.tap { |year_values| value = year_values.last }
    end
    mix(values, years.size)
  end

  def untouched(years, share) = mix(growth(years.values.flatten(1), share), years.size)

  # What a mix bought at the first close is worth each day, with +share+ of it in the first fund.
  def growth(days, share)
    first, second = days.first.last
    days.map { |_, (first_now, second_now)| (share * first_now / first) + ((1 - share) * second_now / second) }
  end

  def mix(values, years)
    Mix.new(yearly_return: change_percent(1, values.last**(1.0 / years)), worst_fall: worst_fall(values))
  end

  def worst_fall(values)
    peak = 0
    values.map { |value| -change_percent(peak = [peak, value].max, value) }.max
  end
end
