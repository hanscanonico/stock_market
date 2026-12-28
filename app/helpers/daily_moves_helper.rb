# frozen_string_literal: true

module DailyMovesHelper
  def daily_move_size(size) = t("daily_moves.size", size: size)

  def this_year_moves_text(index, size)
    key = index.usual(size) ? "now" : "now_alone"
    t("daily_moves.#{key}_html", count: index.this_year(size), size: daily_move_size(size), year: index.last_date.year,
                                 date: l(index.last_date, format: :session), usual: index.usual(size)&.round)
  end

  def daily_moves_chart_words(index)
    counts = index.chart.values
    size = daily_move_size(DailyMoves::IndexPage::DRAWN_SIZE)
    { title: t("daily_moves.chart.title", size: size),
      label: t("daily_moves.chart.label", name: index.name, size: size, from: counts.keys.first),
      texts: counts.map do |year, (rises, falls)|
        [year.to_s, t("daily_moves.chart.rises", count: rises), t("daily_moves.chart.falls", count: falls)]
      end,
      short_names: decade_names(counts.keys) }
  end

  def day_now_text(live, size, count)
    t("daily_moves.today#{'_so_far' if live.moving?}", count: count, size: daily_move_size(size), year: live.date.year)
  end

  def move_records_text(index, size)
    most_year, most = index.most(size)
    fewest_year, fewest = index.fewest(size)
    t("daily_moves.records", size: daily_move_size(size), most: most, most_year: most_year,
                             fewest: fewest, fewest_year: fewest_year)
  end

  def move_frequency(sessions, total)
    total.zero? ? "—" : t("daily_moves.one_in", count: article_number(sessions.fdiv(total), precision: 0))
  end
end
