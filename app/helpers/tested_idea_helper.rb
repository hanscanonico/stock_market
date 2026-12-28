# frozen_string_literal: true

module TestedIdeaHelper
  # Each test one step away, with the name of what it changes.
  def tested_idea_names(idea) = idea.ideas.index_with { |example| example.template.name }

  def tested_asset_names(idea)
    idea.assets.index_with do |example|
      example.symbol == "SPY" ? t("homepage.tested_idea.sp500") : arena_asset_label(example.symbol)
    end
  end

  # What the stake became with the idea, then simply held.
  def tested_idea_figures(idea)
    test = idea.test
    beat = test.beat_holding?
    [{ name: idea.name, value: test.final_value, drop: test.max_drawdown_pct, better: beat },
     { name: t("homepage.tested_idea.holding"), value: test.benchmark_value, drop: test.benchmark_max_drawdown_pct,
       better: !beat }]
  end

  def tested_idea_chart_words(idea)
    { title: t("homepage.tested_idea.chart", amount: arena_money(Arena::Backtest::STAKE)),
      label: arena_example_line(idea.test), names: [idea.name, t("homepage.tested_idea.holding")] }
  end
end
