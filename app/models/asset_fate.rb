# frozen_string_literal: true

class AssetFate < Data.define(:kind, :year)
  KINDS = %w[bankrupt seized conservatorship delisted collapsed issuer_bankrupt].freeze

  def self.from_config(attrs)
    attrs && new(kind: attrs.fetch("kind"), year: attrs.fetch("year"))
  end

  def initialize(kind:, year:)
    raise ArgumentError, "unknown fate kind: #{kind.inspect}" unless KINDS.include?(kind)
    raise ArgumentError, "fate year must be an Integer: #{year.inspect}" unless year.is_a?(Integer)

    super
  end
end
