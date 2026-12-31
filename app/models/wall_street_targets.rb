# frozen_string_literal: true

module WallStreetTargets
  Source = Data.define(:publisher, :url, :published_on)
  Revision = Data.define(:level, :source)
  Target = Data.define(:bank, :level, :source, :revision) do
    def lowered? = revision.level < level
  end

  # Every figure is an average. +count+ is the number of strategists, or of banks for one made from an outlook;
  # +banks_by+ names who averaged the investment banks' targets, when it isn't Bloomberg's survey of strategists.
  Forecast = Data.define(:year, :level, :as_of, :count, :banks_by, :sources, :outlook)

  Outlook = Data.define(:year, :targets) do
    def level = targets.sum(&:level).fdiv(targets.size)

    def forecast
      Forecast.new(year: year, level: level, as_of: nil, count: targets.size, banks_by: nil,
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
    Forecast.new(year: year, level: survey["level"], as_of: survey["as_of"], count: survey["strategists"],
                 banks_by: survey["banks_by"], sources: [SOURCES.fetch(survey["source"])], outlook: false)
  end.freeze

  FORECASTS = merge(OUTLOOKS.map(&:forecast), SURVEYS).freeze

  def self.forecasts = FORECASTS

  def self.newest_outlook = OUTLOOKS.max_by(&:year)
end
