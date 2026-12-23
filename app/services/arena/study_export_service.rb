# frozen_string_literal: true

require "csv"

module Arena
  # The results of a study as a CSV file, one line for each replay.
  class StudyExportService
    include Callable

    # +columns+ are the study's own, as { name in the file => attribute }.
    def initialize(rows:, columns:)
      @rows = rows
      @columns = columns
    end

    def call
      CSV.generate do |csv|
        csv << ["strategy", "symbol", *@columns.keys, "from", "to", "start_amount", "final_amount"]
        @rows.each { |result| csv << line(result) }
      end
    end

    private

    def line(result)
      [names.fetch(result.example_key), result.example_symbol, *@columns.values.map { |name| result.public_send(name) },
       result.starts_on, result.data_through, Backtest::STAKE, result.final_value]
    end

    def names
      @names ||= RuleTemplate.all.to_h { |template| [template.key, template.name] }
    end
  end
end
