# frozen_string_literal: true

# The names each house agent's decision was offered and didn't hold yet, out of payloads too large to read on each
# visit (docs/adr/0055-arena-offers.md), filled in for the decisions already made.
class CreateArenaOffers < ActiveRecord::Migration[8.1]
  ANALYSTS = {
    "Momentum Rider" => "momentum_5d", "Mean Reverter" => "oversold_rsi", "Breakout Hunter" => "bollinger_breakout",
    "Dog Catcher" => "dog_of_week", "All Weather" => "all_weather", "Mr. Market" => "market_baseline"
  }.freeze

  def up
    create_table :arena_offers do |t|
      t.references :arena_decision, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :asset, null: false, foreign_key: { on_delete: :cascade }
      t.string :analysts, array: true, null: false, default: []
      t.boolean :chosen, null: false, default: false
      t.timestamps
    end
    add_index :arena_offers, %i[arena_decision_id asset_id], unique: true
    fill_in
  end

  def down
    drop_table :arena_offers
  end

  private

  def fill_in
    execute <<~SQL.squish
      INSERT INTO arena_offers (arena_decision_id, asset_id, analysts, chosen, created_at, updated_at)
      SELECT decisions.id, assets.id,
             ARRAY(SELECT keys.value FROM jsonb_array_elements_text(candidate->'flagged_by') WITH ORDINALITY AS flags(label, n)
                   JOIN jsonb_each_text(#{connection.quote(ANALYSTS.to_json)}::jsonb) AS keys ON keys.key = flags.label
                   ORDER BY flags.n),
             candidate->>'symbol' IN (
               SELECT pick->>'symbol' FROM jsonb_array_elements(decisions.picks) WITH ORDINALITY AS ranked(pick, place)
               WHERE place <= (decisions.input_payload->'portfolio'->>'top_n')::int
             ),
             NOW(), NOW()
      FROM arena_decisions decisions
      JOIN arena_agents agents ON agents.id = decisions.arena_agent_id AND agents.user_id IS NULL
      CROSS JOIN LATERAL jsonb_array_elements(decisions.input_payload->'candidates') AS candidate
      JOIN assets ON assets.symbol = candidate->>'symbol'
      WHERE decisions.status = 'succeeded' AND jsonb_typeof(candidate->'holding') IS DISTINCT FROM 'object'
      ON CONFLICT (arena_decision_id, asset_id) DO NOTHING
    SQL
  end
end
