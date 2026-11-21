# frozen_string_literal: true

module Arena
  module Strategies
    # Pure: { asset => ascending Assets::Value rows } and an as-of date in, a best-first
    # [{ asset:, score: }] ranking out. The engine applies top_n.
    class Base
      def initialize(config:, agent: nil)
        @config = config
        @agent = agent
      end

      def top_n
        @config.fetch(:top_n, 5)
      end

      # Trailing rows per asset that #score reads; fewer than the full window only where the ranking cannot change.
      def window_rows
        RecentWindowService::DEFAULT_ROWS
      end

      # @return [Array<Hash{asset:, score:}>] sorted best-first
      def score(_values_by_asset, _as_of)
        raise NotImplementedError
      end
    end
  end
end
