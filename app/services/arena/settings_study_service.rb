# frozen_string_literal: true

module Arena
  # Replays an example with its usual numbers, then with one of them moved at a time. A replay takes any period,
  # not only those that the form offers.
  class SettingsStudyService
    include Callable
    include ExampleStudy

    def initialize(example:)
      @example = example
    end

    def call
      return if window.nil?

      usual = row(replay(@example.config), indicator: nil, field: nil, value: nil, step: nil)
      moved = Setting.all_in(@example.config).product(SettingResult::STEPS).map do |setting, step|
        row(replay(setting.move_in(@example.config, step)), **setting.to_h, step: step)
      end
      store(SettingResult, [usual, *moved])
    end
  end
end
