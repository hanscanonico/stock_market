# frozen_string_literal: true

module Letters
  class DeleteService
    include Callable

    def initialize(letter)
      @letter = letter
    end

    def call
      @letter.destroy!
      LetterTally.record("deleted")
    end
  end
end
