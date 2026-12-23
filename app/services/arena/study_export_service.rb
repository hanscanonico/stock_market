# frozen_string_literal: true

require "csv"

module Arena
  # The results of a study as a CSV file, one line for each replay, in the order of the ready-made strategies.
  class StudyExportService
    include Callable

    def initialize(results:)
      @results = results
    end

    def call
      columns = @results::FILE_COLUMNS
      CSV.generate do |csv|
        csv << ["strategy", "symbol", *columns.keys, "from", "to", "start_amount", "final_amount"]
        @results.recent.order(:id).tests.values.flatten.each { |result| csv << line(result, columns.values) }
      end
    end

    private

    def line(result, attributes)
      [names.fetch(result.example_key), result.example_symbol, *attributes.map { |name| result.public_send(name) },
       result.starts_on, result.data_through, Backtest::STAKE, result.final_value]
    end

    def names
      @names ||= RuleTemplate.all.to_h { |template| [template.key, template.name] }
    end
  end
end
