# frozen_string_literal: true

module LargestUsEtfs
  CONFIG = YAML.load_file(Rails.root.join("config/largest_us_etfs.yml"), permitted_classes: [Date]).freeze
  SYMBOLS = CONFIG.fetch("symbols").freeze
  CHECKED_ON = CONFIG.fetch("checked_on")
end
