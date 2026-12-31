# frozen_string_literal: true

module Letters
  # A new text is dated of the day. A new fall waits, like a new letter, for one that starts after the latest close.
  class UpdateService
    include Callable

    def initialize(letter, attributes:, now: Time.current)
      @letter = letter
      @attributes = attributes
      @now = now
    end

    def call
      @letter.assign_attributes(@attributes)
      @letter.written_on = @now.to_date if @letter.body_changed?
      @letter.assign_attributes(after_date: Fall.last_close_on(@now), **Letter::UNTRIED) if @letter.fall_changed?
      return false unless @letter.save

      LetterTally.record("changed")
      true
    end
  end
end
