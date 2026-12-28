# frozen_string_literal: true

module Contents
  Section = Data.define(:id, :name, :description, :entries, :picture) do
    def initialize(picture: nil, **) = super
  end
  Entry = Data.define(:name, :path, :description, :length)
  Picture = Data.define(:path, :title, :caption, :chart) do
    def zero = chart.levels.find { |level| level.value.zero? }
  end
end
