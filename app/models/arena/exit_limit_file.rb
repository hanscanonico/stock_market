# frozen_string_literal: true

module Arena
  # The tests with some kinds of limits, and the same tests without any.
  ExitLimitFile = Data.define(:kinds) do
    def file_rows
      rows = ExitLimitResult.file_rows.select { |result| result.limit.nil? || kinds.include?(result.limit.first) }
      rows.any?(&:limit) ? rows : []
    end

    def file_columns = { **kinds.index_by { |kind| "#{kind}_pct" }, "worst_drop_pct" => :max_drawdown_pct }
  end
end
