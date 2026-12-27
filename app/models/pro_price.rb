# frozen_string_literal: true

# Euros a month. Stripe charges CURRENT: REGULAR, the price behind price_id_monthly, less what COUPON takes off.
module ProPrice
  CURRENT = 5
  REGULAR = 9
  CURRENCY = "EUR"
  COUPON = "launch-price"

  # How long after the first payment it is refunded on request, by hand in Stripe.
  GUARANTEE = 30.days
end
