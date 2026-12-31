# frozen_string_literal: true

module Letters
  # Saves a letter and asks its address to confirm it. The answer is the same whether or not the address has letters:
  # the day's allowance is judged first, and only a mailbox with few confirmations gets one.
  class WriteService
    include Callable

    Result = Data.define(:letter, :state) do
      def sent? = state == :sent
      def full? = state == :full
    end

    def initialize(attributes:, locale:)
      @letter = Letter.new(**attributes, locale: locale.to_s, written_on: Date.current)
    end

    def call
      return answer(:invalid) unless @letter.valid?
      return answer(:full) unless LetterTally.confirmations_left_today.positive?

      save if room?
      answer(:sent)
    end

    private

    def room?
      Letter.where(email: @letter.email).count < Letter::PER_ADDRESS &&
        CrossEmailMailbox.confirmation_allowed?(@letter.email)
    end

    def save
      @letter.save!
      CrossEmailMailbox.record(@letter.email)
      LetterTally.record("written")
      LetterDeliveryJob.perform_later(@letter.id, "confirmation")
    end

    def answer(state) = Result.new(letter: @letter, state: state)
  end
end
