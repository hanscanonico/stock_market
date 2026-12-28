# frozen_string_literal: true

module Assistant
  # What a test became with one of its numbers changed, as its page tells it to its owner.
  class SettingsCheckResult
    include Formatting

    # Nil for a test without a result, or without a number to change.
    def self.of(backtest)
      panel = Arena::SettingsCheckPanel.build(backtest: backtest, owner: true, ability: Ability.new(backtest.user))
      new(panel) if panel
    end

    def initialize(panel)
      @panel = panel
    end

    delegate :allowed?, to: :@panel

    # Nil until the check is asked for.
    def facts
      case @panel.state
      when :done then { verdict: helpers.arena_settings_check_line(test), versions: versions, keep_in_mind: caveats }
      when :running then { status: "running", runs_done: @panel.done_count, runs: @panel.versions_count }
      when :nothing then { note: I18n.t("arena.settings_check.nothing") }
      end
    end

    # Nil unless it would take too long to start.
    def too_long
      I18n.t("arena.settings_check.too_long", count: @panel.versions_count) if @panel.state == :too_long
    end

    private

    def test = @panel.test

    def versions
      test.settings.map do |setting|
        tried = Arena::SettingResult::STEPS.filter_map do |step|
          { changed_to: setting.moved(step), ended_with_usd: test.became(setting, step) } if test.tried?(setting, step)
        end
        { number: helpers.arena_setting_name(setting), tried: tried }
      end
    end

    def caveats = helpers.arena_settings_check_caveats(@panel, left_out: I18n.t("assistant.versions_left_out"))
  end
end
