# frozen_string_literal: true

module Arena
  # The letters of the Claude models on the monthly round of one month, best ranked first, Claude's words or not.
  class LettersPage
    attr_reader :ends_on, :letters

    def self.build(month:)
      ends_on = Date.strptime(month, "%Y-%m").end_of_month
      letters = Letter.of_month(ends_on).includes(round: :agent).order("arena_rounds.rank").to_a
      raise ActiveRecord::RecordNotFound if letters.empty?

      new(ends_on: ends_on, letters: letters)
    end

    def initialize(ends_on:, letters:)
      @ends_on = ends_on
      @letters = letters
    end

    def month_param = Letter.month_param(ends_on)
  end
end
