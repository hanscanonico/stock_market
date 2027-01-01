# frozen_string_literal: true

# A picture drawn for a shared link, kept until its page's figures move: docs/adr/0070-share-pictures.md.
class SharePicture < ApplicationRecord
  # About 20 KB each: at most 160 MB in all, whatever addresses a crawler makes up.
  KEPT = { "instrument" => 3000, "comparison" => 1500, "backtest" => 1500, "market_event" => 1500,
           "drawdown" => 500 }.freeze

  validates :kind, inclusion: { in: KEPT.keys }
  validates :subject, :locale, :version, presence: true
  validates :png, exclusion: { in: [nil] } # empty for figures with nothing to draw

  scope :drawn_since, ->(time) { where(updated_at: time..) }

  def self.for(picture) = find_by(kind: picture.kind, subject: picture.subject, locale: I18n.locale.to_s)

  # The oldest of a kind go first.
  def self.keep_the_newest(kind)
    kept = where(kind: kind).order(updated_at: :desc).limit(KEPT.fetch(kind)).select(:id)
    where(kind: kind).where.not(id: kept).delete_all
  end
end
