# frozen_string_literal: true

module Letters
  # Saves a letter and asks its address to confirm it. The answer is the same whether or not the address has letters.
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
      return answer(:full) unless LetterTally.mail_left_today.positive?

      save if Letter.where(email: @letter.email).count < Letter::PER_ADDRESS
      answer(:sent)
    end

    private

    def save
      @letter.save!
      LetterTally.record("written")
      LetterDeliveryJob.perform_later(@letter.id, "confirmation")
    end

    def answer(state) = Result.new(letter: @letter, state: state)
  end
end
