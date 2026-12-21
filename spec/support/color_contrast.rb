# frozen_string_literal: true

# WCAG 2.2 contrast ratio between two [red, green, blue] colors, each channel from 0 to 255.
module ColorContrast
  AA_TEXT = 4.5

  def self.ratio(first, second)
    dark, light = [first, second].map { |rgb| luminance(rgb) }.minmax
    (light + 0.05) / (dark + 0.05)
  end

  def self.luminance(rgb)
    red, green, blue = rgb.map do |value|
      channel = value / 255.0
      channel <= 0.04045 ? channel / 12.92 : ((channel + 0.055) / 1.055)**2.4
    end
    (0.2126 * red) + (0.7152 * green) + (0.0722 * blue)
  end
end
