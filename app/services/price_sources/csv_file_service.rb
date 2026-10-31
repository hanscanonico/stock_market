# frozen_string_literal: true

module PriceSources
  class CsvFileService
    def initialize(path)
      @path = path
    end

    # Ignores the port's symbol: and since:, as a file may backfill older dates. A bad file raises ArgumentError:
    # an operator passed it, so neither of the port's errors fits.
    def fetch(**)
      CsvRowsService.call(@path)
    end
  end
end
