# frozen_string_literal: true

module YearNumbersHelper
  # Nil until bin/year_pictures has drawn the year.
  def year_numbers_card(year) = "year_#{year}".then { |card| card if SeoHelper.share_card?(card) }
  def year_numbers_card_alt(year) = (t("seo.share_cards.year", year: year) if year_numbers_card(year))

  def year_numbers_dates(numbers)
    key = if numbers.live?
            "dates_live"
          elsif numbers.waiting?
            "dates_waiting"
          else
            "dates"
          end
    t("markets.numbers.#{key}", date: l(numbers.last_date, format: :long))
  end

  def year_number_path(number)
    case number.key
    when :with_dividends then instrument_path(symbol: Markets::YearNumbers::WITH_DIVIDENDS, anchor: "asset-years-title")
    when :records then record_highs_path
    when :fall then yearly_falls_path
    when :best_day, :worst_day then market_day_address(number.figures[:date])
    when :big_moves then daily_moves_path
    when :markets then "#ranked_markets"
    when :sectors then sectors_path
    when :forecast then wall_street_forecasts_path
    when :claude then arena_claude_path
    end
  end

  # [name or nil, figure] for each line of a number.
  def year_number_lines(number)
    figures = number.figures
    case number.key
    when :markets then year_number_pair(figures, "markets.ranking.names")
    when :sectors then year_number_pair(figures, "markets.names")
    when :forecast then %i[said change].map { [t("markets.numbers.forecast.#{it}"), article_percent(figures[it])] }
    when :claude then [[nil, t("markets.numbers.claude.figure", **figures.slice(:beaten, :finished))]]
    when :records, :big_moves then [[nil, number_with_delimiter(figures[:count])]]
    else [[nil, article_percent(figures[:change])]]
    end
  end

  def year_number_detail(number)
    figures = number.figures
    case number.key
    when :fall then t("markets.numbers.fall.detail", from: fall_day(figures[:from], figures[:to].year),
                                                     to: fall_day(figures[:to], figures[:to].year))
    when :best_day, :worst_day then fall_day(figures[:date], figures[:date].year)
    when :claude then t("markets.numbers.claude.detail", count: figures[:finished])
    end
  end

  def year_number_usual(number)
    usual = number.usual or return
    value = usual.value
    case number.key
    when :claude then arena_monkeys(value)
    when :fall then year_number_usual_text(number.key, usual, article_percent(value.abs, signed: false))
    when :with_dividends then year_number_usual_text(number.key, usual, article_percent(value))
    else year_number_usual_text(number.key, usual, number_with_delimiter(value))
    end
  end

  private

  def year_number_pair(figures, names)
    %i[best worst].map { |side| [t(figures[side], scope: names), article_percent(figures[:"#{side}_change"])] }
  end

  def year_number_usual_text(key, usual, value)
    first, last = usual.years.minmax
    t("markets.numbers.#{key}.usual", value: value, years: [first, last].uniq.join("–"), first: first, last: last)
  end
end
