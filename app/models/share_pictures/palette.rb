# frozen_string_literal: true

module SharePictures
  # The light theme's colours, read from the stylesheet that defines them.
  module Palette
    TOKENS = Rails.root.join("app/assets/stylesheets/00-tokens-brand.css")

    def self.[](name) = colors.fetch(name.to_s)

    def self.colors
      @colors ||= begin
        declared = TOKENS.read[/:root\s*\{(.*?)\}/m, 1].scan(/--([\w-]+):\s*([^;]+);/).to_h
        resolved = declared.transform_values { |value| resolve(value.strip, declared) }
        resolved.select { |_, value| value.match?(/\A#\h{6}\z/) }
      end
    end

    def self.resolve(value, declared)
      reference = value[/\Avar\(--([\w-]+)\)\z/, 1]
      reference ? resolve(declared.fetch(reference, "").strip, declared) : value
    end
    private_class_method :resolve
  end
end
