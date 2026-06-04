# frozen_string_literal: true

module Arena
  module Strategies
    # Base for house strategies. A strategy is a pure value object: given
    # +{ asset => [ascending Assets::Value] }+ and an as-of date it returns a
    # best-first ranking +[{ asset:, score: }]+. The engine applies +top_n+.
    class Base
      def initialize(config:)
        @config = config
      end

      def top_n
        @config.fetch(:top_n, 5)
      end

      # @return [Array<Hash{asset:, score:}>] sorted best-first
      def score(_values_by_asset, _as_of)
        raise NotImplementedError
      end
    end
  end
end
