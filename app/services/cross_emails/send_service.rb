# frozen_string_literal: true

module CrossEmails
  # The email of each address whose cross came, then the address is deleted. What the day's mail allowance leaves out
  # goes on a later run, oldest confirmation first.
  class SendService
    include Callable

    Due = Data.define(:cross_email, :cross, :result)
    REFUSED_DAYS = 3.days

    # An address that the mail server refuses for good takes no share of the day's mail.
    def call
      left = CrossEmailTally.crosses_left_today
      return if left.zero?

      due.each do |due|
        break if left.zero?

        left -= 1 if send_one(due)
      end
    end

    private

    def due
      waiting = CrossEmail.confirmed.includes(:asset).order(:confirmed_at, :id).to_a
      results = waiting.map(&:asset).uniq.index_with { Articles::AverageCrossesService.call(symbol: it.symbol) }
      waiting.filter_map { |cross_email| due_on(cross_email, results[cross_email.asset]) }
    end

    def due_on(cross_email, result)
      return unless result

      cross = result.crosses.find { it.golden == cross_email.golden && it.date > cross_email.after_date }
      Due.new(cross_email: cross_email, cross: cross, result: result) if cross
    end

    # Under the row's lock, so that a second run waits and then finds it gone. A retry sends the same body, as the
    # idempotency key asks: the renewal token is kept before the transaction that a refusal rolls back.
    def send_one(due)
      keep_renewal_token(due.cross_email)
      CrossEmail.transaction do
        cross_email = CrossEmail.lock.includes(:asset).find_by(id: due.cross_email.id) or next

        CrossEmailMailer.cross(cross_email, due.cross, due.result).deliver_now
        cross_email.destroy!
        CrossEmailTally.record("sent")
        true
      end
    rescue Net::SMTPFatalError, Net::SMTPSyntaxError => e
      refused(due.cross_email, e)
      false
    rescue Net::SMTPError => e
      raise HiddenAddress.refusal(e), cause: nil
    end

    def keep_renewal_token(cross_email)
      cross_email.with_lock do
        cross_email.update!(renewal_token: CrossEmailRenewal.for(cross_email).token) unless cross_email.renewal_token
      end
    rescue ActiveRecord::RecordNotFound
      nil
    end

    # A refusal for good can be the mail account's rather than the address's: the address goes only once refused for
    # REFUSED_DAYS, and only the first refusal is reported.
    def refused(cross_email, error)
      report(error, cross_email) if cross_email.refusals.zero?
      first = cross_email.first_refused_at || Time.current
      return cross_email.destroy! if first <= REFUSED_DAYS.ago

      cross_email.update!(refusals: cross_email.refusals + 1, first_refused_at: first)
    end

    def report(error, cross_email)
      Rails.error.report(HiddenAddress.refusal(error), context: { cross_email_id: cross_email.id })
    end
  end
end
