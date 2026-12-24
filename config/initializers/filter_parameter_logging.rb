# Partial match: :passw also filters password.
Rails.application.config.filter_parameters += [
  :passw, :email, :secret, :token, :_key, :crypt, :salt, :certificate, :otp, :ssn, :cvv, :cvc,
  "push_subscription.endpoint", "push_subscription.p256dh", "push_subscription.auth", /\Aendpoint\z/
]
