# frozen_string_literal: true

module Letters
  class ConfirmService
    include Callable

    def initialize(letter, now: Time.current)
      @letter = letter
      @now = now
    end

    def call
      @letter.with_lock do
        next if @letter.confirmed?

        @letter.update!(confirmed_at: @now, after_date: Fall.last_close_on(@now), **Letter::UNTRIED)
        LetterTally.record("confirmed")
      end
    end
  end
end
