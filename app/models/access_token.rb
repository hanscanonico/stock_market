# frozen_string_literal: true

# What an AI assistant signs in with, in place of its user (ADR 0035). Only the digest is kept.
class AccessToken < ApplicationRecord
  PREFIX = "vl_"
  LONGEST_NAME = 60

  belongs_to :user

  # Known only to the object that created it.
  attr_reader :secret

  validates :name, presence: true, length: { maximum: LONGEST_NAME }
  validates :digest, presence: true, uniqueness: true

  scope :newest_first, -> { order(created_at: :desc, id: :desc) }

  before_validation :draw_secret, on: :create

  class << self
    def authenticate(secret)
      find_by(digest: digest_of(secret))&.tap(&:note_use)
    end

    def digest_of(secret) = Digest::SHA256.hexdigest(secret.to_s)
  end

  def note_use
    update!(last_used_at: Time.current) unless last_used_at&.after?(1.minute.ago)
  end

  private

  def draw_secret
    @secret = "#{PREFIX}#{SecureRandom.base58(40)}"
    self.digest = self.class.digest_of(@secret)
  end
end
