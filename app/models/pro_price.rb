# frozen_string_literal: true

# Euros a month. Stripe charges REGULAR, the price behind price_id_monthly, less what COUPON takes off.
module ProPrice
  REGULAR = 9
  LAUNCH = 5
  CURRENCY = "EUR"
  COUPON = "launch-price"
end
