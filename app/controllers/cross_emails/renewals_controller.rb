# frozen_string_literal: true

module CrossEmails
  # The click is a new yes, for the cross after the one that was just emailed.
  class RenewalsController < LinkController
    def show; end

    def create
      @cross_email = RenewalService.call(renewal) if renewal
      render "cross_emails/confirmations/create", formats: :html
    end

    private

    def renewal = @renewal ||= CrossEmailRenewal.from_token(params[:token])
    helper_method :renewal

    def link_locale = renewal&.locale
  end
end
