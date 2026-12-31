# frozen_string_literal: true

module CrossEmails
  # Waits for the cross that comes next. The answer is the same whether or not the address was already waiting: the
  # day's allowance is judged first, and only a new address of a mailbox with few confirmations gets one.
  class RequestService
    include Callable

    def initialize(email:, symbol:, locale:)
      @email = email.to_s
      @asset = Asset.find_by(symbol: symbol) if CrossEmail::SYMBOLS.include?(symbol)
      @locale = locale.to_s
    end

    def call
      return :busy unless CrossEmailTally.confirmations_left_today.positive?

      cross_email = CrossEmail.new(email: @email, asset: @asset, locale: @locale, **AwaitedCross.of(@asset))
      return cross_email.errors.of_kind?(:email, :taken) ? :sent : :invalid unless cross_email.valid?
      return :sent unless CrossEmailMailbox.confirmation_allowed?(cross_email.email)

      cross_email.save!(validate: false)
      CrossEmailMailbox.record(cross_email.email)
      CrossEmailTally.record("requested")
      CrossEmailMailer.confirmation(cross_email).deliver_later
      :sent
    rescue ActiveRecord::RecordNotUnique
      :sent
    end
  end
end
