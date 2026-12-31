# frozen_string_literal: true

require "net/smtp"

module Letters
  # One email about one letter, under the letter's lock, so that a second job for it finds it sent or gone. The
  # letter itself leaves once: it is deleted in the transaction that sends it.
  class DeliveryService
    include Callable

    KINDS = %w[confirmation arrival reminder].freeze

    class MailServerUnavailable < StandardError; end
    class MailServerRefused < StandardError; end

    def initialize(letter_id, kind, now: Time.current)
      raise ArgumentError, "unknown letter email: #{kind.inspect}" unless KINDS.include?(kind)

      @letter_id = letter_id
      @kind = kind
      @now = now
    end

    def call
      Letter.transaction do
        letter = Letter.lock.find_by(id: @letter_id)
        deliver(letter) if letter && wanted?(letter)
      end
    # A mail server's answer can quote the address: only the class and code of the error reach the logs and Sentry.
    rescue *EmailDeliveryJob::PASSING_ERRORS => e
      raise MailServerUnavailable, e.class.name, cause: nil
    rescue Net::SMTPError => e
      raise MailServerRefused, [e.class.name, e.response&.status].compact.join(" "), cause: nil
    end

    private

    def wanted?(letter)
      case @kind
      when "confirmation" then !letter.confirmed?
      when "arrival" then letter.due?(Fall.new(letter.fall).entered_on)
      when "reminder" then letter.reminder_due?(@now)
      end
    end

    def deliver(letter)
      LetterMailer.with(delivery_id: "letter-#{@kind}-#{letter.id}").public_send(@kind, letter).deliver_now
      after_delivery(letter)
    end

    def after_delivery(letter)
      case @kind
      when "arrival" then letter.destroy!
      when "reminder" then letter.update!(reminded_at: @now)
      end
      LetterTally.record(@kind) unless @kind == "confirmation"
    end
  end
end
