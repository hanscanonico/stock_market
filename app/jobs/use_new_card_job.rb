# frozen_string_literal: true

class UseNewCardJob < ApplicationJob
  queue_as :default
  self.enqueue_after_transaction_commit = true

  PASSING_ERRORS = [Stripe::APIConnectionError, Stripe::APIError, Stripe::RateLimitError].freeze

  retry_on(*PASSING_ERRORS, wait: :polynomially_longer, attempts: 8)

  def perform(user) = Billing::UseNewCardService.call(user)
end
