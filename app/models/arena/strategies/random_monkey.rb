# frozen_string_literal: true

require "digest"

module Arena
  module Strategies
    # The humbling control group: deterministic pseudo-random picks, reproducible
    # for a given (symbol, date, salt) so seeding and specs are stable.
    class RandomMonkey < Base
      def window_rows
        1
      end

      def score(values_by_asset, as_of)
        salt = @config.fetch(:seed_salt, "monkey")

        scored = values_by_asset.filter_map do |asset, values|
          next if values.empty?

          seed = Digest::SHA256.hexdigest("#{asset.symbol}-#{as_of}-#{salt}").to_i(16)
          { asset: asset, score: seed }
        end
        scored.sort_by { |pick| -pick[:score] }
      end
    end
  end
end
