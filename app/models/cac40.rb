# frozen_string_literal: true

module Cac40
  CONFIG = YAML.load_file(Rails.root.join("config/cac_40.yml"), permitted_classes: [Date]).freeze
  SYMBOLS = CONFIG.fetch("symbols").freeze
  CHECKED_ON = CONFIG.fetch("checked_on")
end
