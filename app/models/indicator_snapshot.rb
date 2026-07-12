# frozen_string_literal: true

# Persisted value of one indicator series for an asset on a date — a derived
# projection of the immutable OHLCV rows, rebuilt by Indicators::SnapshotProjectionService,
# never a source of truth. Keyed by spec_key (see Indicators::IndicatorSpec) so a
# nullable period doesn't break uniqueness.
class IndicatorSnapshot < ApplicationRecord
  belongs_to :asset

  validates :date, :kind, :output, :spec_key, presence: true

  scope :for_spec, ->(spec_key) { where(spec_key: spec_key) }
  scope :on_or_before, ->(date) { where(date: ..date).order(date: :desc) }

  # Upsert the value for one (asset, date, spec), keeping the projection
  # idempotent: re-running a projection overwrites rather than duplicates.
  def self.record!(asset_id:, date:, spec:, value:)
    # Deliberate upsert: snapshots are a rebuildable projection with no
    # invariants beyond presence, and re-running a projection must overwrite in
    # place rather than duplicate or raise.
    upsert( # rubocop:disable Rails/SkipsModelValidations
      {
        asset_id: asset_id, date: date, kind: spec.kind, period: spec.period,
        params_digest: spec.params_digest, output: spec.output, spec_key: spec.spec_key,
        value: value, created_at: Time.current, updated_at: Time.current
      },
      unique_by: :index_indicator_snapshots_uniqueness,
      on_duplicate: Arel.sql(
        "kind = excluded.kind, period = excluded.period, " \
        "params_digest = excluded.params_digest, output = excluded.output, " \
        "value = excluded.value, updated_at = excluded.updated_at"
      )
    )
  end
end
