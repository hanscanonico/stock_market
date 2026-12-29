# frozen_string_literal: true

module Assets
  # Of a ranking of strategies, the best ones beside simply holding.
  module ShortRanking
    SHOWN = 3

    def shown_rows = rows - other_rows

    # The others, for an asset without a page of its own that ranks them all.
    def folded_rows = own_page? ? [] : other_rows

    def best_note
      I18n.t("assets.show.strategy_tests.best", count: SHOWN) if other_rows.any?
    end

    private

    def other_rows = rows.select(&:rule).drop(SHOWN)
  end
end
