# frozen_string_literal: true

module SharePictures
  # The strategy and simply holding, always side by side, as the page shows them to whoever has the link.
  class BacktestPicture < Picture
    attr_reader :backtest

    def self.find(token:)
      backtest = Arena::Backtest.without_series.status_succeeded.find_by(token: token.to_s)
      new(backtest: backtest) if backtest
    end

    def initialize(backtest:)
      super()
      @backtest = backtest
    end

    def kind = "backtest"
    def subject = backtest.token
    def route = :share_picture_backtest
    def path_params = { token: backtest.token }
    def fallback = "arena"
    def listed? = backtest.example_key?
    def alt = I18n.t("share_pictures.backtest.alt")

    # Never the name its owner gave it: only the names of our lists.
    def card(view)
      page = Arena::BacktestPage.for_example(Arena::Backtest.find(backtest.id))
      lines = lines_of(page.backtest)
      return unless page.benchmark? && lines.all? { |line| line.points.size > 1 }

      dates = I18n.t("share_pictures.backtest.dates", from: session(view, page.starts_on),
                                                      to: session(view, page.ends_on))
      Card.new(title: page.title, subtitle: plain(view.arena_backtest_verdict(page)), dates: dates,
               figures: figures(view, page, lines), chart: chart(view, lines))
    end

    private

    def lines_of(replay)
      colors = [Arena::LineChart::AGENT_COLOR, Arena::LineChart::BENCHMARK_COLOR]
      [replay.equity, replay.benchmark].zip(colors).map do |points, color|
        Card::Line.new(points: points.map { |day, value| [Date.iso8601(day), value.to_f] }, color: color)
      end
    end

    def chart(view, lines)
      days = lines.first.points
      log = lines.flat_map(&:points).all? { it.last.positive? }
      Card::Chart.new(lines: lines, baseline: Arena::Backtest::STAKE, log: log,
                      from: session(view, days.first.first), to: session(view, days.last.first))
    end

    def stamps = [backtest.finished_at.to_i]

    def figures(view, page, lines)
      [figure(view, I18n.t("share_pictures.backtest.strategy"), page.total_return_pct, color: lines.first.color),
       figure(view, I18n.t("share_pictures.backtest.holding", asset: view.arena_held_name(page.benchmark_symbol)),
              page.benchmark_return_pct, color: lines.last.color)]
    end
  end
end
