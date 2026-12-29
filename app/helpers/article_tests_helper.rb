# frozen_string_literal: true

module ArticleTestsHelper
  # The home page's card in a guide: a strategy that it explains, on an asset that the reader changes.
  def article_test(key, symbol = "SPY", frame: Arena::TestedIdea::GUIDE_FRAME)
    article_data_block("tested_idea", Arena::TestedIdea.build(Arena::Example.find(key, symbol), frame: frame))
  end
end
