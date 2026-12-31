# frozen_string_literal: true

module WallStreetTargets
  Source = Data.define(:publisher, :url, :published_on)
  Revision = Data.define(:level, :source)
  Target = Data.define(:bank, :level, :source, :revision) do
    def lowered? = revision.level < level
  end

  # +count+ is the number of strategists, or of banks for one made from an outlook.
  Forecast = Data.define(:year, :level, :measure, :as_of, :count, :sources, :outlook) do
    def median? = measure == :median
  end

  Outlook = Data.define(:year, :targets) do
    def level = targets.sum(&:level).fdiv(targets.size)

    def forecast
      Forecast.new(year: year, level: level, measure: :average, as_of: nil, count: targets.size,
                   sources: targets.map(&:source).uniq, outlook: true)
    end
  end

  # Oldest first. A year with a survey takes its figure, which counts more strategists than an outlook's list.
  def self.merge(outlooks, surveys) = (outlooks + surveys).index_by(&:year).sort.map(&:last)

  FILE = YAML.load_file(Rails.root.join("config/wall_street_forecasts.yml"), permitted_classes: [Date]).freeze
  SOURCES = FILE.fetch("sources").transform_values { |source| Source.new(**source.symbolize_keys) }.freeze

  OUTLOOKS = FILE.fetch("outlooks").map do |year, targets|
    Outlook.new(year: year, targets: targets.map do |target|
      revision = target["revision"]&.then { Revision.new(level: it["level"], source: SOURCES.fetch(it["source"])) }
      Target.new(bank: target["bank"], level: target["level"], source: SOURCES.fetch(target["source"]),
                 revision: revision)
    end)
  end.freeze

  SURVEYS = FILE.fetch("surveys").map do |year, survey|
    Forecast.new(year: year, level: survey["level"], measure: survey["measure"].to_sym, as_of: survey["as_of"],
                 count: survey["strategists"], sources: [SOURCES.fetch(survey["source"])], outlook: false)
  end.freeze

  FORECASTS = merge(OUTLOOKS.map(&:forecast), SURVEYS).freeze

  def self.forecasts = FORECASTS

  def self.newest_outlook = OUTLOOKS.max_by(&:year)
end
