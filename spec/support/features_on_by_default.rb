# frozen_string_literal: true

# A feature is on until an example sets it, so that taking its flag out of the code changes no other spec (ADR 0011).
class FeaturesOnByDefault < Flipper::Adapters::Memory
  def get(feature) = features.include?(feature.key) ? super : super.merge(boolean: "true")
end

RSpec.configure do |config|
  # Runs after Flipper's own hook, whose adapter it replaces.
  config.before(:suite) do
    adapter = FeaturesOnByDefault.new
    Flipper.configure { |flipper| flipper.adapter { adapter } }
    Flipper.instance = nil
  end
end
