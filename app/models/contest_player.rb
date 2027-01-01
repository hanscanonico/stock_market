# frozen_string_literal: true

# A nickname and five US stocks or funds, hidden from the others until New York opens on the contest's first day.
class ContestPlayer < ApplicationRecord
  PICKS = 5
  NICKNAME_LENGTH = 20

  # A player not yet saved stays out of the list of players the contest shows.
  belongs_to :contest, inverse_of: false

  self.filter_attributes += %i[nickname asset_ids]

  has_secure_token :link_secret
  generates_token_for(:player) { link_secret }

  normalizes :nickname, with: ->(nickname) { PlainName.clean(nickname) }
  normalizes :asset_ids, with: ->(ids) { Array(ids).compact_blank.map(&:to_i).uniq }

  validates :nickname, presence: true, length: { maximum: NICKNAME_LENGTH }
  validates :nickname, uniqueness: { scope: :contest_id, case_sensitive: false }
  validate :nickname_plain
  validate :five_picks, if: -> { new_record? || asset_ids_changed? }
  validate :picks_open, if: -> { new_record? || asset_ids_changed? }

  def self.from_token(token) = find_by_token_for(:player, token.to_s)

  def token = generate_token_for(:player)

  private

  # Nor the name of one of the lines that always play.
  def nickname_plain
    errors.add(:nickname, :link) if PlainName.link?(nickname)
    errors.add(:nickname, :taken) if Contests::Lineup.house_names.any? { it.casecmp?(nickname.to_s) }
  end

  def five_picks
    return errors.add(:asset_ids, :count, count: PICKS) unless asset_ids.size == PICKS

    errors.add(:asset_ids, :inclusion) if Contests::Universe.pickable.where(id: asset_ids).count != PICKS
  end

  def picks_open
    errors.add(:base, :locked, date: I18n.l(contest.starts_on, format: :long)) if contest&.locked?
  end
end
