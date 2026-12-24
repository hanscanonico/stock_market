# frozen_string_literal: true

# Tests are renewed once a week: without this, the ones on record would wait for their turn.
class ComparePastArenaBacktestsWithRandomDates < ActiveRecord::Migration[8.1]
  def up
    Arena::Backtest.reset_column_information
    Arena::Backtest.status_succeeded.find_each do |backtest|
      dates = Arena::RandomDatesService.call(backtest)
      backtest.update_columns(dates.to_h) if dates
    end
  end

  def down; end
end
