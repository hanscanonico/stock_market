# frozen_string_literal: true

module SharePictures
  # Words through Pango with our own font files, lines through an SVG of numbers only, then a PNG of 1200 by 630.
  class DrawService
    include Callable

    WIDTH = 1200
    HEIGHT = 630
    MARGIN = 52
    INNER = WIDTH - (2 * MARGIN)
    TEXT_FLOOR = 552 # X lays the page's title over the picture from 88% of its height
    MOST_POINTS = 600 # about two to a pixel of the chart's width
    FONT_DIR = Rails.root.join("vendor/fonts")
    FONTS = { serif: ["Share Serif Medium", "ShareSerif-Medium.ttf"], sans: ["Share Sans", "ShareSans-Regular.ttf"],
              strong: ["Share Sans SemiBold", "ShareSans-SemiBold.ttf"],
              mono: ["Share Mono Medium", "ShareMono-Medium.ttf"] }.freeze
    ADDRESS = URI(SeoHelper::SITE_URL).host

    # Loaded on the first picture, so that a missing libvips costs a picture, never a boot.
    def self.load_vips
      @load_vips ||= begin
        ENV["PANGOCAIRO_BACKEND"] ||= "fc" # macOS' own font lookup ignores the files handed to it; Linux has no other
        require "vips"
        Vips.concurrency_set(1) # one thread a picture, and nothing kept between pictures: the server has other work
        Vips.cache_set_max(0)
        true
      end
    end

    def initialize(card)
      @card = card
      @texts = []
      @shapes = []
    end

    def call
      self.class.load_vips
      lay_out
      image = Vips::Image.svgload_buffer(svg)
      image = @texts.reduce(image) { |canvas, (text, x, y)| canvas.composite2(text, :over, x: x, y: y) }
      image.flatten(background: rgb(:paper)).write_to_buffer(".png", palette: true, Q: 90, effort: 7)
    end

    private

    def lay_out
      header
      y = place(title, MARGIN, 96) + 14
      if @card.subtitle
        y = place(fit(@card.subtitle, :sans, [26, 23, 20], lines: 2, color: :"ink-secondary"), MARGIN,
                  y) + 16
      end
      return sentence(y) if @card.sentence

      y = figures(y) if @card.figures.any?
      chart(y + 12) if @card.chart
    end

    # Above a sentence, the page's heading gives way to it.
    def title
      return fit(@card.title, :strong, [30, 26], lines: 2, color: :accent) if @card.sentence

      fit(@card.title, :serif, [52, 46, 40, 34], lines: 2)
    end

    def header
      place(text("Vantage#{span('Ledger', :accent)}", :serif, 40, escape: false), MARGIN, 30)
      dates = text(@card.dates, :sans, 24, color: :"ink-muted")
      place(dates, WIDTH - MARGIN - dates.width, 30)
      address = text(ADDRESS, :sans, 18, color: :"ink-faint")
      place(address, WIDTH - MARGIN - address.width, 64)
    end

    # As large as it fits, a little above the middle of the room left.
    def sentence(top)
      room = TEXT_FLOOR - top - 16
      words = fit(@card.sentence, :serif, [64, 58, 52, 48, 44, 40, 36, 32, 28], height: room)
      place(words, MARGIN, top + 16 + ((room - words.height) / 3))
    end

    def figures(top)
      width = INNER / @card.figures.size
      bottoms = @card.figures.each_with_index.map do |figure, index|
        figure_at(figure, MARGIN + (index * width), top, width)
      end
      bottoms.max + 4
    end

    def figure_at(figure, left, top, width)
      label_left = left
      if figure.color
        @shapes << %(<rect x="#{left}" y="#{top + 11}" width="26" height="6" rx="3" fill="#{attribute(figure.color)}"/>)
        label_left += 36
      end
      room = width - (label_left - left) - 16
      label = fit(figure.label, :sans, [22, 20, 18], lines: 1, width: room, color: :"ink-muted")
      value = text(figure.value, :mono, 42, color: figure.tone == "unchanged" ? :ink : figure.tone.to_sym)
      place(value, left, place(label, label_left, top) + 4)
    end

    def chart(top)
      chart = @card.chart
      box = { left: MARGIN, right: WIDTH - MARGIN, top: top, bottom: TEXT_FLOOR - 34 }
      scale = Scale.new(chart, box)
      @shapes << scale.baseline
      chart.lines.each { |line| @shapes << scale.polyline(sampled(line.points), line.color) }
      place(text(chart.from, :sans, 20, color: :"ink-muted"), MARGIN, box[:bottom] + 10)
      to = text(chart.to, :sans, 20, color: :"ink-muted")
      place(to, WIDTH - MARGIN - to.width, box[:bottom] + 10)
    end

    def sampled(points)
      step = (points.size / MOST_POINTS.to_f).ceil
      step > 1 ? [points.first, *points.each_slice(step).map(&:last)] : points
    end

    def svg
      <<~SVG
        <svg xmlns="http://www.w3.org/2000/svg" width="#{WIDTH}" height="#{HEIGHT}">
        <rect width="#{WIDTH}" height="#{HEIGHT}" fill="#{Palette[:paper]}"/><rect width="#{WIDTH}" height="12" fill="#{Palette[:ink]}"/>
        #{@shapes.join("\n")}
        </svg>
      SVG
    end

    # Returns the bottom of what it placed.
    def place(image, left, top)
      @texts << [image, left.round, top.round]
      top.round + image.height
    end

    # The largest size that fits, or the smallest cut to the room.
    def fit(words, face, sizes, width: INNER, lines: nil, height: nil, color: :ink)
      sizes.each do |size|
        image = text(words, face, size, width: width, color: color)
        room = height || (size * 1.35 * lines).round
        return image if image.width <= width && image.height <= room
        return image.crop(0, 0, [image.width, width].min, [image.height, room].min) if size == sizes.last
      end
    end

    def text(words, face, size, width: nil, color: :ink, escape: true)
      family, file = FONTS.fetch(face)
      markup = span(escape ? CGI.escapeHTML(words.to_s) : words, color)
      Vips::Image.text(markup, font: "#{family} #{size}", fontfile: FONT_DIR.join(file).to_s, rgba: true, dpi: 72,
                               **({ width: width } if width))
    end

    def span(markup, color) = %(<span foreground="#{Palette[color]}">#{markup}</span>)
    def attribute(value) = CGI.escapeHTML(value.to_s)
    def rgb(name) = Palette[name].delete("#").scan(/../).map(&:hex)

    # Where each date and value falls in the chart's box.
    class Scale
      PADDING = 0.06

      def initialize(chart, box)
        @chart = chart
        @box = box
        days = chart.lines.flat_map { |line| line.points.map(&:first) }
        @first_day, @last_day = days.minmax
        values = chart.lines.flat_map { |line| line.points.map(&:last) } << chart.baseline
        @low, @high = values.map { |value| measure(value) }.minmax
        spread = [@high - @low, 1e-9].max
        @low -= spread * PADDING
        @high += spread * PADDING
      end

      def baseline
        y = y_of(@chart.baseline)
        %(<line x1="#{@box[:left]}" x2="#{@box[:right]}" y1="#{y}" y2="#{y}" stroke="#{Palette[:"line-strong"]}" \
          stroke-width="2" stroke-dasharray="6 6"/>)
      end

      def polyline(points, color)
        coordinates = points.map { |day, value| "#{x_of(day)},#{y_of(value)}" }.join(" ")
        %(<polyline points="#{coordinates}" fill="none" stroke="#{CGI.escapeHTML(color.to_s)}" stroke-width="4" \
          stroke-linejoin="round" stroke-linecap="round"/>)
      end

      private

      def measure(value) = @chart.log ? Math.log(value) : value.to_f

      def x_of(day)
        span = [(@last_day - @first_day).to_f, 1].max
        format("%.1f", @box[:left] + ((day - @first_day) / span * (@box[:right] - @box[:left])))
      end

      def y_of(value)
        share = (measure(value) - @low) / (@high - @low)
        format("%.1f", @box[:bottom] - (share * (@box[:bottom] - @box[:top])))
      end
    end
  end
end
