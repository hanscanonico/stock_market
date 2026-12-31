# frozen_string_literal: true

module Letters
  # The email of a letter whose fall has come: the letter, then where the index stands and what past falls did.
  class Arrival
    delegate :body, :written_on, to: :@letter
    delegate :size, :entered_on, :under_way?, to: :@fall
    delegate :last_close, :last_date, :high, to: :result

    def self.build(letter) = new(letter)

    def initialize(letter)
      @letter = letter
      @fall = Fall.new(letter.fall)
    end

    def change = ((last_close / high.close) - 1) * 100
    def since_year = history.first_date.year
    def earlier_count = earlier.size

    # Nil until half of the earlier falls were back at their high.
    def median_days_back = (history.median_days(earlier) if earlier.any?)

    private

    def result = @fall.result

    def history
      corrections = (size == Letter::FALLS.first ? @fall : Fall.new(Letter::FALLS.first)).result
      @history ||= Corrections::IndexPage::Index.new(name: "S&P 500", symbol: Fall::SYMBOL, result: corrections)
    end

    # Each fall starts once the one before is over, so those that reached their low before this one began came first.
    def earlier
      @earlier ||= history.finished.select { |fall| fall.low_on < entered_on && fall.depth <= -size }
    end
  end
end
