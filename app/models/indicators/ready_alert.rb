# frozen_string_literal: true

module Indicators
  # The settings of an alert on a condition that a page or a guide names.
  module ReadyAlert
    ALL = YAML.load_file(Rails.root.join("config/ready_alerts.yml")).to_h do |key, settings|
      [key.to_sym, settings.symbolize_keys.freeze]
    end.freeze

    def self.fetch(key) = ALL.fetch(key)
  end
end
