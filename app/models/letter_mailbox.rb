# frozen_string_literal: true

# One row per confirmation of a letter sent, under the keyed hash of the mailbox that receives it, never the address.
class LetterMailbox < ApplicationRecord
  MEMORY = 30.days
  CONFIRMATIONS = 3

  def self.confirmation_allowed?(email)
    where(digest: Mailbox.digest(email), created_at: MEMORY.ago..).count < CONFIRMATIONS
  end

  def self.record(email) = create!(digest: Mailbox.digest(email))
end
