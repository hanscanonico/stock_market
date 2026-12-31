# frozen_string_literal: true

require "net/smtp"

module Letters
  # One email about one letter, under the letter's lock, so that a second job for it finds it sent or gone. The
  # letter itself leaves once: it is deleted in the transaction that sends it.
  class DeliveryService
    include Callable

    KINDS = %w[confirmation arrival reminder].freeze
    # Resend sends once per idempotency key for 24 hours: an attempt older than this may have gone without our knowing.
    KEY_LIFE = 20.hours
    REFUSED_DAYS = 3.days
    # Answers, and failures to connect, that say for sure that nothing left, so that a later attempt may send.
    NOT_SENT = [EmailDeliveryJob::RefusedForNow, Net::SMTPServerBusy, Net::OpenTimeout, SocketError, OpenSSL::SSL::SSLError,
                Errno::ECONNREFUSED, Errno::EHOSTUNREACH, Errno::ENETUNREACH].freeze

    class MailServerUnavailable < StandardError; end
    class OutcomeUnknown < StandardError; end

    def initialize(letter_id, kind, now: Time.current)
      raise ArgumentError, "unknown letter email: #{kind.inspect}" unless KINDS.include?(kind)

      @letter_id = letter_id
      @kind = kind
      @now = now
    end

    def call
      return unless mark_attempt

      locked { |letter| deliver(letter) }
    rescue Net::SMTPFatalError, Net::SMTPSyntaxError => e
      refused(e)
    rescue *NOT_SENT => e
      Letter.find_by(id: @letter_id)&.update!(forgotten_attempt)
      raise MailServerUnavailable, e.class.name, cause: nil
    rescue *EmailDeliveryJob::PASSING_ERRORS => e
      raise MailServerUnavailable, e.class.name, cause: nil
    rescue Net::SMTPError => e
      raise CrossEmails::HiddenAddress.refusal(e), cause: nil
    end

    private

    # Committed before the email goes, so that a run long after a lost answer knows an attempt was made.
    def mark_attempt
      locked do |letter|
        next outcome_unknown(letter) if letter.attempted_at&.before?(KEY_LIFE.before(@now))

        @marked_attempt = letter.attempted_at.nil?
        letter.update!(attempted_at: @now) if @marked_attempt
        letter
      end
    end

    # Nothing left this time, but an earlier attempt may still have gone: its time stays.
    def forgotten_attempt = @marked_attempt ? { attempted_at: nil } : {}

    def locked
      Letter.transaction do
        letter = Letter.lock.find_by(id: @letter_id)
        yield letter if letter && wanted?(letter)
      end
    end

    def wanted?(letter)
      case @kind
      when "confirmation" then !letter.confirmed?
      when "arrival" then letter.due?(Fall.new(letter.fall).entered_on)
      when "reminder" then letter.reminder_due?(@now)
      end
    end

    def deliver(letter)
      LetterMailer.with(delivery_id: "letter-#{@kind}-#{letter.id}").public_send(@kind, letter).deliver_now
      done(letter)
      LetterTally.record(@kind) unless @kind == "confirmation"
    end

    # Never twice: rather than risk a second email, the letter is held, apart from the runs, until the owner sends it
    # again or Maintenance::RetentionJob deletes it. A reminder or a confirmation counts as sent.
    def outcome_unknown(letter)
      Rails.error.report(OutcomeUnknown.new("letter #{@kind} attempted at #{letter.attempted_at.iso8601}"),
                         context: { letter_id: letter.id })
      @kind == "arrival" ? letter.update!(held_at: @now) : done(letter)
      nil
    end

    def done(letter)
      case @kind
      when "arrival" then letter.destroy!
      when "reminder" then letter.update!(reminded_at: @now, **Letter::UNTRIED)
      else letter.update!(attempted_at: nil)
      end
    end

    # A refusal for good can be the mail account's rather than the address's: the letter goes only once refused for
    # REFUSED_DAYS, and only the first refusal is reported.
    def refused(error)
      letter = Letter.find_by(id: @letter_id) or return
      report(error) if letter.refusals.zero?
      first = letter.first_refused_at || @now
      return letter.destroy! if first <= REFUSED_DAYS.before(@now)

      letter.update!(refusals: letter.refusals + 1, first_refused_at: first, **forgotten_attempt)
    end

    def report(error)
      Rails.error.report(CrossEmails::HiddenAddress.refusal(error), context: { letter_id: @letter_id })
    end
  end
end
