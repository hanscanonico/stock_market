# frozen_string_literal: true

module CrossEmails
  # The click in the email at a cross proved the address, so the next cross needs no confirmation. Returns what waits
  # for that address and index, the row it made or one already there.
  class RenewalService
    include Callable

    def initialize(renewal)
      @renewal = renewal
    end

    def call
      asset = @renewal.asset
      cross_email = CrossEmail.new(email: @renewal.email, asset: asset, locale: @renewal.locale,
                                   confirmed_at: Time.current, **AwaitedCross.of(asset))
      return waiting(asset) unless cross_email.save

      CrossEmailTally.record("renewed")
      cross_email
    rescue ActiveRecord::RecordNotUnique
      waiting(asset)
    end

    private

    def waiting(asset) = asset && CrossEmail.find_by(email: @renewal.email, asset: asset)
  end
end
