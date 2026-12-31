# frozen_string_literal: true

module Letters
  # The form, with where the S&P 500 stands against each fall a letter can wait for.
  class NewPage
    attr_reader :letter

    def self.build(letter:, full: false) = new(letter: letter, full: full)

    def initialize(letter:, full:)
      @letter = letter
      @full = full
    end

    def full? = @full
    def falls = @falls ||= Letter::FALLS.map { |size| Fall.new(size) }
    # The falls of 10%, which hold those of 20%.
    def latest = falls.first.result

    # The falls of each size since the first close counted, the one under way included.
    def counts
      @counts ||= Letter::FALLS.index_with { |size| latest.corrections.count { |found| found.depth <= -size } }
    end

    def since_year = latest.first_date.year
  end
end
