# frozen_string_literal: true

module SharePictures
  # Our four faces, the only ones fontconfig is shown: no system font can take their place unnoticed.
  # Plain Ruby, so that the Dockerfile can check them before a new image replaces the running one.
  module Fonts
    DIR = File.expand_path("../../../vendor/fonts", __dir__)
    FACES = { serif: "Share Serif Medium", sans: "Share Sans", strong: "Share Sans SemiBold",
              mono: "Share Mono Medium" }.freeze
    PROBE = "Clôtures −69,4 %"
    # [width, ink] of PROBE at 40 px, between libvips 8.18 on macOS and 8.14.1 in the image: 1 px and 4% apart at most.
    EXPECTED = { serif: [302, 2210], sans: [326, 2495], strong: [334, 3307], mono: [382, 2970] }.freeze
    # Any other face, DejaVu or one of ours, passes one of them by 5% at least: docs/adr/0070-share-pictures.md.
    MARGINS = [0.015, 0.05].freeze

    SETTINGS = {
      "PANGOCAIRO_BACKEND" => "fc", # macOS' own lookup ignores fontconfig; Linux has no other
      "FONTCONFIG_FILE" => File.join(DIR, "fonts.conf")
    }.freeze

    # Fontconfig reads its file once, on the first words drawn. Then the settings go: a browser started later by a spec
    # would inherit them and see no other font.
    def self.load
      @load ||= begin
        before = ENV.to_h.slice(*SETTINGS.keys)
        ENV.update(SETTINGS)
        require "vips"
        Vips::Image.text(PROBE, font: FACES.fetch(:sans)).width
        true
      ensure
        SETTINGS.each_key { |name| ENV[name] = before&.fetch(name, nil) }
      end
    end

    def self.measure(face)
      load
      image = Vips::Image.text(PROBE, font: "#{FACES.fetch(face)} 40", dpi: 72)
      [image.width, (image.avg * image.width * image.height / 255).round]
    end

    def self.wrong
      FACES.keys.filter_map do |face|
        measured = measure(face)
        off = measured.zip(EXPECTED.fetch(face), MARGINS).any? { |got, want, margin| (got - want).abs > want * margin }
        "#{face}: #{measured.inspect}, not #{EXPECTED.fetch(face).inspect}" if off
      end
    end

    def self.check!
      raise "Share picture fonts drawn wrong: #{wrong.join('; ')}" if wrong.any?
    end
  end
end
