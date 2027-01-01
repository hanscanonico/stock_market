# frozen_string_literal: true

module SharePictures
  # What a picture says, written in the page's language: SharePictures::DrawService lays it out.
  Card = Data.define(:title, :dates, :subtitle, :figures, :chart, :sentence) do
    def initialize(title:, dates:, subtitle: nil, figures: [], chart: nil, sentence: nil) = super
  end

  # +tone+ is the change_direction of the value as written; +color+ that of its line.
  Card::Figure = Data.define(:label, :value, :tone, :color)
  # +points+ are [[Date, value]], in order.
  Card::Line = Data.define(:points, :color)
  # +baseline+ is the value that the lines start from; +from+ and +to+ are the dates under the chart, as written.
  Card::Chart = Data.define(:lines, :baseline, :log, :from, :to)
end
