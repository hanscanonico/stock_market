# frozen_string_literal: true

module ProPrice
  # Euros a month. Stripe charges CURRENT: REGULAR, the price behind price_id_monthly, less what COUPON takes off.
  CURRENT = 5
  REGULAR = 9
  CURRENCY = "EUR"
  COUPON = "launch-price"

  # Euros a year, charged as they are, through the Stripe price that has this lookup key.
  YEARLY = 40
  YEARLY_KEY = "pro-yearly"
  YEARLY_SAVING = (CURRENT * 12) - YEARLY

  BILLINGS = { "monthly" => CURRENT, "yearly" => YEARLY }.freeze

  # How long after the first payment it is refunded on request, by hand in Stripe.
  GUARANTEE = 30.days
end
